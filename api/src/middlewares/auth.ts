import type { Request, RequestHandler } from 'express';
import { forbidden, unauthorized } from '../lib/errors.js';
import { verifyAccessToken } from '../lib/tokens.js';
import { User, type Role } from '../modules/users/user.model.js';

/** Exige un jeton d'accès valide ; recharge le rôle et l'état du compte depuis la base (rôle toujours à jour). */
export const authenticate: RequestHandler = async (req, _res, next) => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith('Bearer ')) throw unauthorized('Jeton manquant');

  let userId: string;
  try {
    userId = verifyAccessToken(header.slice(7)).sub;
  } catch {
    throw unauthorized('Jeton invalide ou expiré', 'TOKEN_INVALID');
  }

  const user = await User.findById(userId).select('role isActive').lean();
  if (!user || !user.isActive) throw unauthorized('Compte introuvable ou désactivé', 'TOKEN_INVALID');

  req.user = { id: String(user._id), role: user.role };
  next();
};

/** Autorisation par rôle (à placer après authenticate). */
export const requireRole =
  (...roles: Role[]): RequestHandler =>
  (req, _res, next) => {
    if (!req.user || !roles.includes(req.user.role)) throw forbidden('Rôle insuffisant');
    next();
  };

export const currentUser = (req: Request): { id: string; role: Role } => {
  if (!req.user) throw unauthorized();
  return req.user;
};
