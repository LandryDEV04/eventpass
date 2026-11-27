import { Router } from 'express';
import { idParams } from '../../lib/schemas.js';
import { authenticate, requireRole } from '../../middlewares/auth.js';
import { validate } from '../../middlewares/validate.js';
import * as c from './club.controller.js';
import { createClubBody, listClubsQuery, updateClubBody } from './club.schemas.js';

export const clubRoutes = Router();
clubRoutes.use(authenticate);
clubRoutes.get('/', validate({ query: listClubsQuery }), c.list);
clubRoutes.post('/', requireRole('organizer', 'admin'), validate({ body: createClubBody }), c.create);
clubRoutes.get('/:id', validate({ params: idParams }), c.get);
clubRoutes.patch('/:id', requireRole('organizer', 'admin'), validate({ params: idParams, body: updateClubBody }), c.update);
