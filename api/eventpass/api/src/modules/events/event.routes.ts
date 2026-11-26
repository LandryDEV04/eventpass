import { Router } from 'express';
import { idParams } from '../../lib/schemas.js';
import { authenticate, requireRole } from '../../middlewares/auth.js';
import { validate } from '../../middlewares/validate.js';
import * as checkins from '../checkins/checkin.controller.js';
import { listCheckInsQuery, syncBody } from '../checkins/checkin.schemas.js';
import * as tickets from '../tickets/ticket.controller.js';
import { listTicketsQuery } from '../tickets/ticket.schemas.js';
import * as c from './event.controller.js';
import { createEventBody, listEventsQuery, staffBody, staffParams, updateEventBody } from './event.schemas.js';

export const eventRoutes = Router();
eventRoutes.use(authenticate);

const organizerOrAdmin = requireRole('organizer', 'admin');

eventRoutes.get('/', validate({ query: listEventsQuery }), c.list);
eventRoutes.post('/', organizerOrAdmin, validate({ body: createEventBody }), c.create);
eventRoutes.get('/:id', validate({ params: idParams }), c.get);
eventRoutes.patch('/:id', organizerOrAdmin, validate({ params: idParams, body: updateEventBody }), c.update);
eventRoutes.post('/:id/publish', organizerOrAdmin, validate({ params: idParams }), c.publish);
eventRoutes.post('/:id/cancel', organizerOrAdmin, validate({ params: idParams }), c.cancel);
eventRoutes.get('/:id/stats', organizerOrAdmin, validate({ params: idParams }), c.stats);

// Personnel d'entrée
eventRoutes.post('/:id/staff', organizerOrAdmin, validate({ params: idParams, body: staffBody }), c.addStaff);
eventRoutes.delete('/:id/staff/:userId', organizerOrAdmin, validate({ params: staffParams }), c.removeStaff);

// Inscriptions
eventRoutes.post('/:id/tickets', validate({ params: idParams }), tickets.register);
eventRoutes.get('/:id/tickets', organizerOrAdmin, validate({ params: idParams, query: listTicketsQuery }), tickets.listForEvent);

// Contrôle d'accès
const scanners = requireRole('staff', 'organizer', 'admin');
eventRoutes.post('/:id/checkins/sync', scanners, validate({ params: idParams, body: syncBody }), checkins.sync);
eventRoutes.get('/:id/checkins', scanners, validate({ params: idParams, query: listCheckInsQuery }), checkins.list);
