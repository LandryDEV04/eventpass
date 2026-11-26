import type { Request, Response } from 'express';
import { currentUser } from '../../middlewares/auth.js';
import { getValid } from '../../middlewares/validate.js';
import type { CreateClubInput, ListClubsQuery, UpdateClubInput } from './club.schemas.js';
import * as service from './club.service.js';

export async function list(req: Request, res: Response) {
  res.json(await service.listClubs(getValid<ListClubsQuery>(req, 'query')));
}

export async function get(req: Request, res: Response) {
  res.json({ club: await service.getClub(getValid<{ id: string }>(req, 'params').id) });
}

export async function create(req: Request, res: Response) {
  res.status(201).json({ club: await service.createClub(currentUser(req), getValid<CreateClubInput>(req, 'body')) });
}

export async function update(req: Request, res: Response) {
  const { id } = getValid<{ id: string }>(req, 'params');
  res.json({ club: await service.updateClub(currentUser(req), id, getValid<UpdateClubInput>(req, 'body')) });
}
