import type { Request, Response } from 'express';
import { currentUser } from '../../middlewares/auth.js';
import { getValid } from '../../middlewares/validate.js';
import type { ListTicketsQuery } from './ticket.schemas.js';
import * as service from './ticket.service.js';

const idOf = (req: Request) => getValid<{ id: string }>(req, 'params').id;

export async function register(req: Request, res: Response) {
  res.status(201).json({ ticket: await service.registerForEvent(currentUser(req), idOf(req)) });
}

export async function cancel(req: Request, res: Response) {
  res.json({ ticket: await service.cancelTicket(currentUser(req), idOf(req)) });
}

export async function get(req: Request, res: Response) {
  res.json({ ticket: await service.getTicket(currentUser(req), idOf(req)) });
}

export async function listMine(req: Request, res: Response) {
  res.json(await service.listMyTickets(currentUser(req), getValid<ListTicketsQuery>(req, 'query')));
}

export async function listForEvent(req: Request, res: Response) {
  res.json(await service.listEventTickets(currentUser(req), idOf(req), getValid<ListTicketsQuery>(req, 'query')));
}
