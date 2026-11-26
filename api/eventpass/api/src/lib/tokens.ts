import { createHash, randomBytes } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { config } from '../config.js';
import type { Role } from '../modules/users/user.model.js';

const ISSUER = 'eventpass-api';
const AUDIENCE = 'eventpass-app';

export interface AccessPayload {
  sub: string;
  role: Role;
}

export function signAccessToken(userId: string, role: Role): string {
  return jwt.sign({ role }, config.JWT_ACCESS_SECRET, {
    algorithm: 'HS256',
    subject: userId,
    issuer: ISSUER,
    audience: AUDIENCE,
    expiresIn: config.ACCESS_TOKEN_TTL_MINUTES * 60, // courte durée
  });
}

/** Lève une erreur si le jeton est invalide, expiré ou signé avec un autre algorithme (ex. "none"). */
export function verifyAccessToken(token: string): AccessPayload {
  const payload = jwt.verify(token, config.JWT_ACCESS_SECRET, {
    algorithms: ['HS256'],
    issuer: ISSUER,
    audience: AUDIENCE,
  });
  if (typeof payload === 'string' || typeof payload.sub !== 'string') throw new Error('payload invalide');
  return { sub: payload.sub, role: payload['role'] as Role };
}

/** Jeton de rafraîchissement opaque : 256 bits d'aléa. Seul son hash SHA-256 est stocké en base. */
export const generateRefreshToken = (): string => randomBytes(32).toString('base64url');
export const hashToken = (token: string): string => createHash('sha256').update(token).digest('hex');
