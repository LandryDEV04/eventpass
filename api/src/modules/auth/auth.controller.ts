import type { Request, Response } from 'express';
import { notFound } from '../../lib/errors.js';
import { currentUser } from '../../middlewares/auth.js';
import { getValid } from '../../middlewares/validate.js';
import { User } from '../users/user.model.js';
import type { LoginInput, RefreshInput, RegisterInput } from './auth.schemas.js';
import * as service from './auth.service.js';

export async function register(req: Request, res: Response) {
  const { user, tokens } = await service.register(getValid<RegisterInput>(req, 'body'));
  res.status(201).json({ user, ...tokens });
}

export async function login(req: Request, res: Response) {
  const { user, tokens } = await service.login(getValid<LoginInput>(req, 'body'));
  res.json({ user, ...tokens });
}

export async function refresh(req: Request, res: Response) {
  res.json(await service.refresh(getValid<RefreshInput>(req, 'body').refreshToken));
}

export async function logout(req: Request, res: Response) {
  await service.logout(getValid<RefreshInput>(req, 'body').refreshToken);
  res.status(204).end();
}

export async function logoutAll(req: Request, res: Response) {
  await service.logoutAll(currentUser(req).id);
  res.status(204).end();
}

export async function me(req: Request, res: Response) {
  const user = await User.findById(currentUser(req).id);
  if (!user) throw notFound('Utilisateur introuvable');
  res.json({ user });
}
