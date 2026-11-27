import { z } from 'zod';
import { boolFlag, isoDate, objectId, paginationQuery } from '../../lib/schemas.js';

export const listEventsQuery = paginationQuery.extend({
  scope: z.enum(['public', 'managed', 'assigned']).optional(), // public (défaut) | mes événements d'organisateur | événements où je suis à l'entrée
  q: z.string().trim().min(1).max(100).optional(),
  clubId: objectId.optional(),
  from: isoDate.optional(),
  to: isoDate.optional(),
  includePast: boolFlag.optional(),
  status: z.enum(['draft', 'published', 'cancelled']).optional(), // scope=managed uniquement
});
export type ListEventsQuery = z.infer<typeof listEventsQuery>;

const eventFields = z.object({
  title: z.string().trim().min(3).max(120),
  description: z.string().trim().max(2000),
  location: z.string().trim().min(2).max(200),
  startsAt: isoDate,
  endsAt: isoDate,
  capacity: z.number().int().min(1).max(100_000).nullable(), // null = illimité
});

export const createEventBody = eventFields
  .extend({ clubId: objectId, description: eventFields.shape.description.default(''), capacity: eventFields.shape.capacity.default(null) })
  .refine((e) => e.endsAt > e.startsAt, { path: ['endsAt'], message: 'doit être postérieure à startsAt' })
  .refine((e) => e.startsAt > new Date(), { path: ['startsAt'], message: 'doit être dans le futur' });
export type CreateEventInput = z.infer<typeof createEventBody>;

export const updateEventBody = eventFields
  .partial()
  .refine((b) => Object.keys(b).length > 0, 'Aucun champ à modifier');
export type UpdateEventInput = z.infer<typeof updateEventBody>;

export const staffBody = z.object({ email: z.string().trim().toLowerCase().email().max(254) });
export const staffParams = z.object({ id: objectId, userId: objectId });
