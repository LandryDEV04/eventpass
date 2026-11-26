import type { Request, RequestHandler } from 'express';
import type { ZodType } from 'zod';
import { unprocessable } from '../lib/errors.js';

type Source = 'params' | 'query' | 'body';

/**
 * Valide body, query et params avec Zod. Les champs inconnus sont supprimés (comportement par défaut de z.object).
 * Les données validées sont lues avec getValid() ; les données brutes ne doivent jamais être utilisées.
 */
export function validate(schemas: Partial<Record<Source, ZodType>>): RequestHandler {
  return (req, _res, next) => {
    req.valid = {};
    const issues: { location: Source; path: string; message: string }[] = [];
    for (const source of ['params', 'query', 'body'] as const) {
      const schema = schemas[source];
      if (!schema) continue;
      const result = schema.safeParse(req[source] ?? {});
      if (result.success) req.valid[source] = result.data;
      else {
        for (const issue of result.error.issues) {
          issues.push({ location: source, path: issue.path.join('.'), message: issue.message });
        }
      }
    }
    if (issues.length > 0) return next(unprocessable('VALIDATION_ERROR', 'Données invalides', issues));
    next();
  };
}

export const getValid = <T>(req: Request, source: Source): T => req.valid[source] as T;
