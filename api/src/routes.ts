import { Router } from 'express';
import type { createLimiters } from './middlewares/rateLimit.js';
import { adminRoutes } from './modules/admin/admin.routes.js';
import { authRoutes } from './modules/auth/auth.routes.js';
import { checkInRoutes } from './modules/checkins/checkin.routes.js';
import { clubRoutes } from './modules/clubs/club.routes.js';
import { eventRoutes } from './modules/events/event.routes.js';
import { ticketRoutes } from './modules/tickets/ticket.routes.js';

export function apiRouter(limiters: ReturnType<typeof createLimiters>): Router {
  const r = Router();
  r.use('/auth', authRoutes(limiters));
  r.use('/clubs', clubRoutes);
  r.use('/events', eventRoutes);
  r.use('/tickets', ticketRoutes);
  r.use('/checkins', checkInRoutes);
  r.use('/admin', adminRoutes);
  return r;
}
