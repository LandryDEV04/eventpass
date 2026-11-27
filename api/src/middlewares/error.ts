import type { ErrorRequestHandler, RequestHandler } from 'express';
import mongoose from 'mongoose';
import { AppError } from '../lib/errors.js';
import { logger } from '../lib/logger.js';

/** Format d'erreur unique : { error: { code, message, details?, requestId } } */
export const notFoundHandler: RequestHandler = (req, _res, next) => {
  next(new AppError(404, 'ROUTE_NOT_FOUND', `Route inconnue : ${req.method} ${req.path}`));
};

interface HttpLikeError extends Error {
  status?: number;
  expose?: boolean;
  type?: string;
  code?: number | string;
}

export const errorHandler: ErrorRequestHandler = (err: HttpLikeError, req, res, _next) => {
  let status = 500;
  let code = 'INTERNAL_ERROR';
  let message = 'Erreur interne du serveur';
  let details: unknown;

  if (err instanceof AppError) {
    ({ status, code, message, details } = err);
  } else if (err.type === 'entity.too.large') {
    status = 413;
    code = 'PAYLOAD_TOO_LARGE';
    message = 'Corps de requête trop volumineux';
  } else if (err.type === 'entity.parse.failed') {
    status = 400;
    code = 'INVALID_JSON';
    message = 'JSON invalide';
  } else if (err instanceof mongoose.Error.CastError) {
    status = 400;
    code = 'INVALID_ID';
    message = 'Identifiant invalide';
  } else if (err.code === 11000) {
    status = 409;
    code = 'DUPLICATE';
    message = 'Cette ressource existe déjà';
  } else if (err.expose && typeof err.status === 'number' && err.status < 500) {
    status = err.status;
    code = 'BAD_REQUEST';
    message = err.message;
  }

  // Jamais de stack trace ni de détail interne vers le client ; tout est journalisé côté serveur.
  if (status >= 500) logger.error({ err, requestId: req.requestId, path: req.path }, 'unhandled error');

  res.status(status).json({ error: { code, message, ...(details !== undefined && { details }), requestId: req.requestId } });
};
