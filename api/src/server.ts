import { createApp } from './app.js';
import { config } from './config.js';
import { connectDb, disconnectDb } from './db.js';
import { logger } from './lib/logger.js';

await connectDb(config.MONGODB_URI);
const server = createApp().listen(config.PORT, () => logger.info(`EventPass API sur le port ${config.PORT}`));

const shutdown = (signal: string) => {
  logger.info(`${signal} reçu, arrêt en cours`);
  server.close(() => void disconnectDb().then(() => process.exit(0)));
  setTimeout(() => process.exit(1), 10_000).unref();
};
process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));
process.on('unhandledRejection', (reason) => logger.error({ err: reason }, 'unhandledRejection'));
