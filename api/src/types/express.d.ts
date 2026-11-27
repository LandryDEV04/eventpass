import type { Role } from '../modules/users/user.model.js';

declare module 'express-serve-static-core' {
  interface Request {
    requestId: string;
    /** Résultat de la validation Zod (req.query est en lecture seule dans Express 5). */
    valid: { body?: unknown; query?: unknown; params?: unknown };
    user?: { id: string; role: Role };
  }
}
