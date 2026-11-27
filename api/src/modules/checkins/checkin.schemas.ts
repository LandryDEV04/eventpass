import { z } from 'zod';
import { isoDate, paginationQuery } from '../../lib/schemas.js';

const payload = z.string().min(20).max(300);

export const scanBody = z.object({ payload });
export type ScanInput = z.infer<typeof scanBody>;

export const syncBody = z.object({
  scans: z
    .array(
      z.object({
        clientOpId: z.string().regex(/^[A-Za-z0-9_-]{8,64}$/, 'identifiant invalide'), // généré par l'appli, stable entre deux tentatives
        payload,
        scannedAt: isoDate,
      }),
    )
    .min(1)
    .max(100),
});
export type SyncInput = z.infer<typeof syncBody>;

export const listCheckInsQuery = paginationQuery;
