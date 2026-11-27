import { z } from 'zod';
import { paginationQuery } from '../../lib/schemas.js';

export const listTicketsQuery = paginationQuery.extend({
  status: z.enum(['confirmed', 'waitlisted', 'cancelled', 'used']).optional(),
});
export type ListTicketsQuery = z.infer<typeof listTicketsQuery>;
