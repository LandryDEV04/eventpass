import { randomUUID } from 'node:crypto';
import cors from 'cors';
import express, { type RequestHandler } from 'express';
import helmet from 'helmet';
import { pinoHttp } from 'pino-http';
import { config as defaultConfig, type Config } from './config.js';
import { logger } from './lib/logger.js';
import { errorHandler, notFoundHandler } from './middlewares/error.js';
import { createLimiters } from './middlewares/rateLimit.js';
import { apiRouter } from './routes.js';

const requestId: RequestHandler = (req, res, next) => {
  req.requestId = randomUUID(); // jamais repris du client
  res.setHeader('X-Request-Id', req.requestId);
  next();
};

export function createApp(cfg: Config = defaultConfig) {
  const app = express();
  const limiters = createLimiters(cfg);

  app.disable('x-powered-by');
  app.set('trust proxy', cfg.TRUST_PROXY); // 0 en local ; 1 derrière le proxy de l'hébergeur (sinon la limitation de débit voit l'IP du proxy)

  app.use(requestId);
  if (cfg.NODE_ENV !== 'test') app.use(pinoHttp({ logger, genReqId: (req) => (req as { requestId?: string }).requestId ?? randomUUID() }));
  app.use(helmet());
  app.use(
    cors({
      origin: cfg.corsOrigins.length > 0 ? cfg.corsOrigins : false, // liste blanche ; l'app mobile n'a pas besoin de CORS
      methods: ['GET', 'POST', 'PATCH', 'DELETE'],
      allowedHeaders: ['Content-Type', 'Authorization'],
      maxAge: 600,
    }),
  );
  app.use(limiters.global);
  app.use(express.json({ limit: '32kb' })); // limite de taille du corps

  app.get('/health', (_req, res) => {
    res.json({ status: 'ok' });
  });
  app.use('/api/v1', apiRouter(limiters));

  app.use(notFoundHandler);
  app.use(errorHandler);
  return app;
}
