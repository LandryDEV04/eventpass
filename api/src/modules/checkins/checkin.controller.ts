import type { Request, Response } from 'express';
import { currentUser } from '../../middlewares/auth.js';
import { getValid } from '../../middlewares/validate.js';
import type { ScanInput, SyncInput } from './checkin.schemas.js';
import * as service from './checkin.service.js';

export async function scan(req: Request, res: Response) {
  const { checkIn, holder } = await service.scanTicket(currentUser(req), getValid<ScanInput>(req, 'body').payload, { mode: 'online' });
  res.json({ valid: true, checkIn, holder });
}

export async function sync(req: Request, res: Response) {
  const { id } = getValid<{ id: string }>(req, 'params');
  res.json(await service.syncScans(currentUser(req), id, getValid<SyncInput>(req, 'body')));
}

export async function list(req: Request, res: Response) {
  const { id } = getValid<{ id: string }>(req, 'params');
  const { page, limit } = getValid<{ page: number; limit: number }>(req, 'query');
  res.json(await service.listCheckIns(currentUser(req), id, page, limit));
}
