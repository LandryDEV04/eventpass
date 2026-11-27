import { z } from 'zod';
import { paginationQuery } from '../../lib/schemas.js';

export const listClubsQuery = paginationQuery.extend({
  q: z.string().trim().min(1).max(100).optional(),
});
export type ListClubsQuery = z.infer<typeof listClubsQuery>;

export const createClubBody = z.object({
  name: z.string().trim().min(2).max(80),
  description: z.string().trim().max(1000).default(''),
});
export type CreateClubInput = z.infer<typeof createClubBody>;

export const updateClubBody = createClubBody
  .partial()
  .refine((b) => Object.keys(b).length > 0, 'Aucun champ à modifier');
export type UpdateClubInput = z.infer<typeof updateClubBody>;
