import mongoose from 'mongoose';
import { MongoMemoryServer } from 'mongodb-memory-server';
import request from 'supertest';
import { createApp } from '../src/app.js';
import { connectDb, disconnectDb } from '../src/db.js';
import { hashPassword } from '../src/lib/password.js';
import { User, type Role } from '../src/modules/users/user.model.js';

export const API = '/api/v1';
export const PASSWORD = 'Passw0rd-test-123';
export const app = createApp();

let mongod: MongoMemoryServer | undefined;
const external = process.env['MONGODB_URI_TEST']; // ex. mongodb://127.0.0.1:27017 (service MongoDB de la CI ou instance locale)

export async function startDb(): Promise<void> {
  if (external) {
    await connectDb(external, `eventpass_test_${process.pid}_${Date.now()}`);
  } else {
    mongod = await MongoMemoryServer.create();
    await connectDb(mongod.getUri(), 'eventpass_test');
  }
}

export async function stopDb(): Promise<void> {
  if (external) await mongoose.connection.dropDatabase();
  await disconnectDb();
  await mongod?.stop();
}

export async function clearDb(): Promise<void> {
  await Promise.all(Object.values(mongoose.connection.collections).map((c) => c.deleteMany({})));
}

export interface TestUser {
  id: string;
  email: string;
  name: string;
  token: string;
  refreshToken: string;
}

let counter = 0;
export const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

/** Crée un utilisateur du rôle demandé (organizer/participant via l'API, staff/admin directement en base) et le connecte. */
export async function createUser(role: Role): Promise<TestUser> {
  const n = ++counter;
  const email = `${role}${n}.${Date.now()}@test.local`;
  const name = `${role} ${n}`;
  if (role === 'participant' || role === 'organizer') {
    const res = await request(app).post(`${API}/auth/register`).send({ email, password: PASSWORD, name, role });
    return { id: res.body.user.id, email, name, token: res.body.accessToken, refreshToken: res.body.refreshToken };
  }
  await User.create({ email, name, role, passwordHash: await hashPassword(PASSWORD) });
  const res = await request(app).post(`${API}/auth/login`).send({ email, password: PASSWORD });
  return { id: res.body.user.id, email, name, token: res.body.accessToken, refreshToken: res.body.refreshToken };
}

export const inHours = (h: number): string => new Date(Date.now() + h * 3_600_000).toISOString();

/** Organisateur + club + événement (publié par défaut). capacity: nombre, ou null pour illimité. */
export async function setupEvent(opts: { capacity?: number | null; published?: boolean; title?: string } = {}) {
  const organizer = await createUser('organizer');
  const club = (
    await request(app).post(`${API}/clubs`).set(auth(organizer.token)).send({ name: `Club ${++counter} ${Date.now()}` })
  ).body.club;
  const created = await request(app)
    .post(`${API}/events`)
    .set(auth(organizer.token))
    .send({
      clubId: club.id,
      title: opts.title ?? 'Soirée de test',
      location: 'Amphi A',
      startsAt: inHours(24),
      endsAt: inHours(27),
      capacity: opts.capacity === undefined ? 5 : opts.capacity,
    });
  const eventId: string = created.body.event.id;
  if (opts.published !== false) await request(app).post(`${API}/events/${eventId}/publish`).set(auth(organizer.token));
  return { organizer, club, eventId };
}

export async function register(user: TestUser, eventId: string) {
  return request(app).post(`${API}/events/${eventId}/tickets`).set(auth(user.token));
}
