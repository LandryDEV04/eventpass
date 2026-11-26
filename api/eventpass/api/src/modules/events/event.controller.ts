import type { Request, Response } from 'express';
import { currentUser } from '../../middlewares/auth.js';
import { getValid } from '../../middlewares/validate.js';
import type { CreateEventInput, ListEventsQuery, UpdateEventInput } from './event.schemas.js';
import * as service from './event.service.js';

const idOf = (req: Request) => getValid<{ id: string }>(req, 'params').id;
// Les routes d'écriture ci-dessous ne sont accessibles qu'aux gestionnaires : la vue "gestionnaire" est donc toujours correcte.
const managed = (e: Parameters<typeof service.eventView>[0]) => ({ event: service.eventView(e, true) });

export async function list(req: Request, res: Response) {
  res.json(await service.listEvents(currentUser(req), getValid<ListEventsQuery>(req, 'query')));
}

export async function get(req: Request, res: Response) {
  const actor = currentUser(req);
  const event = await service.getVisibleEvent(actor, idOf(req));
  res.json({ event: service.eventView(event, service.canManageEvent(actor, event)) });
}

export async function create(req: Request, res: Response) {
  res.status(201).json(managed(await service.createEvent(currentUser(req), getValid<CreateEventInput>(req, 'body'))));
}

export async function update(req: Request, res: Response) {
  res.json(managed(await service.updateEvent(currentUser(req), idOf(req), getValid<UpdateEventInput>(req, 'body'))));
}

export async function publish(req: Request, res: Response) {
  res.json(managed(await service.publishEvent(currentUser(req), idOf(req))));
}

export async function cancel(req: Request, res: Response) {
  res.json(managed(await service.cancelEvent(currentUser(req), idOf(req))));
}

export async function addStaff(req: Request, res: Response) {
  res.json(managed(await service.addStaff(currentUser(req), idOf(req), getValid<{ email: string }>(req, 'body').email)));
}

export async function removeStaff(req: Request, res: Response) {
  const { id, userId } = getValid<{ id: string; userId: string }>(req, 'params');
  res.json(managed(await service.removeStaff(currentUser(req), id, userId)));
}

export async function stats(req: Request, res: Response) {
  res.json({ stats: await service.eventStats(currentUser(req), idOf(req)) });
}
