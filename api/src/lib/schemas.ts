import { z } from 'zod';

/** Identifiant MongoDB (24 hex). Rejette tout objet / opérateur ($ne, …) : protection NoSQL injection. */
export const objectId = z.string().regex(/^[a-f0-9]{24}$/i, 'Identifiant invalide');

/** Date ISO 8601 stricte (avec fuseau) convertie en Date. */
export const isoDate = z
  .string()
  .datetime({ offset: true })
  .transform((s) => new Date(s));

/** Booléen de query-string ("true" / "false"). */
export const boolFlag = z.enum(['true', 'false']).transform((v) => v === 'true');

export const idParams = z.object({ id: objectId });

export const paginationQuery = z.object({
  page: z.coerce.number().int().min(1).max(10_000).default(1),
  limit: z.coerce.number().int().min(1).max(50).default(20), // taille de page plafonnée
});

export interface PageMeta {
  page: number;
  limit: number;
  total: number;
  totalPages: number;
}

export const pageMeta = (page: number, limit: number, total: number): PageMeta => ({
  page,
  limit,
  total,
  totalPages: Math.max(1, Math.ceil(total / limit)),
});
