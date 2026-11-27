import { Router } from 'express';
import { authenticate, requireRole } from '../../middlewares/auth.js';
import { validate } from '../../middlewares/validate.js';
import * as c from './checkin.controller.js';
import { scanBody } from './checkin.schemas.js';

export const checkInRoutes = Router();
checkInRoutes.use(authenticate, requireRole('staff', 'organizer', 'admin'));
checkInRoutes.post('/', validate({ body: scanBody }), c.scan);
