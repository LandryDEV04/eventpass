import { Router, type Request, type Response } from 'express';
import { z } from 'zod';
import { conflict, notFound } from '../../lib/errors.js';
import { idParams, pageMeta, paginationQuery } from '../../lib/schemas.js';
import { authenticate, currentUser, requireRole } from '../../middlewares/auth.js';
import { getValid, validate } from '../../middlewares/validate.js';
import { Session } from '../auth/session.model.js';
import { ROLES, User } from '../users/user.model.js';

const listQuery = paginationQuery.extend({ role: z.enum(ROLES).optional() });
const updateBody = z
  .object({ role: z.enum(ROLES).optional(), isActive: z.boolean().optional() })
  .refine((b) => b.role !== undefined || b.isActive !== undefined, 'Aucun champ à modifier');

async function list(req: Request, res: Response) {
  const { page, limit, role } = getValid<z.infer<typeof listQuery>>(req, 'query');
  const filter = role ? { role } : {};
  const [data, total] = await Promise.all([
    User.find(filter).sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit),
    User.countDocuments(filter),
  ]);
  res.json({ data, meta: pageMeta(page, limit, total) });
}

async function update(req: Request, res: Response) {
  const { id } = getValid<{ id: string }>(req, 'params');
  const body = getValid<z.infer<typeof updateBody>>(req, 'body');
  if (id === currentUser(req).id) throw conflict('SELF_UPDATE', 'Un administrateur ne peut pas modifier son propre rôle ou son propre statut');
  const user = await User.findByIdAndUpdate(id, { $set: body }, { returnDocument: 'after', runValidators: true });
  if (!user) throw notFound('Utilisateur introuvable');
  if (body.isActive === false) await Session.updateMany({ user: id, revokedAt: null }, { $set: { revokedAt: new Date() } });
  res.json({ user });
}

export const adminRoutes = Router();
adminRoutes.use(authenticate, requireRole('admin'));
adminRoutes.get('/users', validate({ query: listQuery }), list);
adminRoutes.patch('/users/:id', validate({ params: idParams, body: updateBody }), update);
