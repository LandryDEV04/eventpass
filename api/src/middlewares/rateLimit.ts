import type { Request } from 'express';
import { ipKeyGenerator, rateLimit } from 'express-rate-limit';
import type { Config } from '../config.js';
import { AppError } from '../lib/errors.js';

const WINDOW_MS = 15 * 60 * 1000;

const build = (limit: number, keyGenerator?: (req: Request) => string) =>
  rateLimit({
    windowMs: WINDOW_MS,
    limit,
    standardHeaders: 'draft-7',
    legacyHeaders: false,
    ...(keyGenerator && { keyGenerator }),
    handler: (_req, _res, next) => next(new AppError(429, 'RATE_LIMITED', 'Trop de requêtes, réessayez plus tard')),
  });

export function createLimiters(cfg: Config) {
  return {
    /** Toutes les routes, par IP. */
    global: build(cfg.GLOBAL_RATE_LIMIT_MAX),
    /** register / login / refresh, par IP (limite large : plusieurs étudiants partagent le Wi-Fi du campus). */
    auth: build(cfg.AUTH_RATE_LIMIT_MAX),
    /** login, par adresse e-mail ciblée : freine le brute-force d'un compte, d'où qu'il vienne. */
    login: build(cfg.LOGIN_RATE_LIMIT_MAX, (req) => {
      const email = (req.body as { email?: unknown } | undefined)?.email;
      return `login:${typeof email === 'string' ? email.trim().toLowerCase().slice(0, 254) : ipKeyGenerator(req.ip ?? '')}`;
    }),
  };
}
