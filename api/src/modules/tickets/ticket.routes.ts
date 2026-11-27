import { Router } from 'express';
import { idParams } from '../../lib/schemas.js';
import { authenticate } from '../../middlewares/auth.js';
import { validate } from '../../middlewares/validate.js';
import * as c from './ticket.controller.js';
import { listTicketsQuery } from './ticket.schemas.js';

export const ticketRoutes = Router();
ticketRoutes.use(authenticate);
ticketRoutes.get('/me', validate({ query: listTicketsQuery }), c.listMine); // avant /:id
ticketRoutes.get('/:id', validate({ params: idParams }), c.get);
ticketRoutes.post('/:id/cancel', validate({ params: idParams }), c.cancel);
