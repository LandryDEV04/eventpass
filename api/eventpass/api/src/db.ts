import mongoose from 'mongoose';
import { logger } from './lib/logger.js';

export async function connectDb(uri: string, dbName?: string): Promise<void> {
  mongoose.set('strictQuery', true);
  await mongoose.connect(uri, { ...(dbName && { dbName }), serverSelectionTimeoutMS: 10_000 });
  // Construit les index (A10) avant d'accepter du trafic.
  await Promise.all(Object.values(mongoose.models).map((m) => m.init()));
  logger.info('MongoDB connecté, index prêts');
}

export const disconnectDb = (): Promise<void> => mongoose.disconnect();
