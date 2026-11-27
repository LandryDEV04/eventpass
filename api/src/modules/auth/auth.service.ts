import { randomUUID } from 'node:crypto';
import { config } from '../../config.js';
import { conflict, unauthorized } from '../../lib/errors.js';
import { getDummyHash, hashPassword, verifyPassword } from '../../lib/password.js';
import { generateRefreshToken, hashToken, signAccessToken } from '../../lib/tokens.js';
import { User, type UserDoc } from '../users/user.model.js';
import { Session } from './session.model.js';
import type { LoginInput, RegisterInput } from './auth.schemas.js';

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  tokenType: 'Bearer';
  expiresIn: number; // secondes
}

async function issueTokens(user: UserDoc, familyId: string = randomUUID()): Promise<TokenPair> {
  const refreshToken = generateRefreshToken();
  await Session.create({
    user: user._id,
    familyId,
    tokenHash: hashToken(refreshToken),
    expiresAt: new Date(Date.now() + config.REFRESH_TOKEN_TTL_DAYS * 86_400_000),
  });
  return {
    accessToken: signAccessToken(String(user._id), user.role),
    refreshToken,
    tokenType: 'Bearer',
    expiresIn: config.ACCESS_TOKEN_TTL_MINUTES * 60,
  };
}

export async function register(input: RegisterInput) {
  const passwordHash = await hashPassword(input.password);
  let user: UserDoc;
  try {
    user = await User.create({
      email: input.email,
      name: input.name,
      role: 'participant',
      requestedRole: input.requestedRole ?? null,
      passwordHash,
    });
  } catch (err) {
    if ((err as { code?: number }).code === 11000) throw conflict('EMAIL_TAKEN', 'Cette adresse e-mail est déjà utilisée');
    throw err;
  }
  return { user, tokens: await issueTokens(user) };
}

export async function login(input: LoginInput) {
  const user = await User.findOne({ email: input.email }).select('+passwordHash');
  // Même durée de calcul et même message que l'e-mail existe ou non : pas d'énumération de comptes.
  const ok = await verifyPassword(user?.passwordHash ?? (await getDummyHash()), input.password);
  if (!user || !ok || !user.isActive) throw unauthorized('E-mail ou mot de passe incorrect', 'INVALID_CREDENTIALS');
  return { user, tokens: await issueTokens(user) };
}

/**
 * Rotation : chaque jeton de rafraîchissement ne sert qu'une fois.
 * Si un jeton déjà utilisé est présenté (vol probable), toute la famille de sessions est révoquée.
 */
export async function refresh(refreshToken: string): Promise<TokenPair> {
  const invalid = () => unauthorized('Session invalide ou expirée', 'REFRESH_INVALID');
  const revokeFamily = (familyId: string) =>
    Session.updateMany({ familyId, revokedAt: null }, { $set: { revokedAt: new Date() } });

  const session = await Session.findOne({ tokenHash: hashToken(refreshToken) });
  if (!session) throw invalid();

  if (session.revokedAt) {
    await revokeFamily(session.familyId);
    throw invalid();
  }
  if (session.expiresAt <= new Date()) throw invalid();

  // Révocation atomique : de deux requêtes concurrentes avec le même jeton, une seule réussit.
  const claimed = await Session.findOneAndUpdate({ _id: session._id, revokedAt: null }, { $set: { revokedAt: new Date() } });
  if (!claimed) {
    await revokeFamily(session.familyId);
    throw invalid();
  }

  const user = await User.findById(session.user);
  if (!user || !user.isActive) throw invalid();
  return issueTokens(user, session.familyId);
}

/** Déconnexion : révoque la session (idempotent). */
export async function logout(refreshToken: string): Promise<void> {
  await Session.updateOne({ tokenHash: hashToken(refreshToken), revokedAt: null }, { $set: { revokedAt: new Date() } });
}

export async function logoutAll(userId: string): Promise<void> {
  await Session.updateMany({ user: userId, revokedAt: null }, { $set: { revokedAt: new Date() } });
}
