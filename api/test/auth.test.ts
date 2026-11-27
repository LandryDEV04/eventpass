import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { config } from '../src/config.js';
import { API, PASSWORD, app, auth, clearDb, createUser, startDb, stopDb } from './helpers.js';

beforeAll(startDb);
afterAll(stopDb);
beforeEach(clearDb);

const signup = (over: Record<string, unknown> = {}) =>
  request(app).post(`${API}/auth/register`).send({ email: 'alice@test.local', password: PASSWORD, name: 'Alice', ...over });

describe('inscription', () => {
  it('hache le mot de passe en Argon2id, stocke le refresh token haché, ne renvoie jamais le hash', async () => {
    const res = await signup();
    expect(res.status).toBe(201);
    expect(res.body.user).toMatchObject({ email: 'alice@test.local', role: 'participant' });
    expect(res.body.user.passwordHash).toBeUndefined();
    expect(res.body.expiresIn).toBe(config.ACCESS_TOKEN_TTL_MINUTES * 60);

    const rawUser = await mongoose.connection.collection('users').findOne({ email: 'alice@test.local' });
    expect(rawUser?.['passwordHash']).toMatch(/^\$argon2id\$/);
    const sessions = await mongoose.connection.collection('sessions').find().toArray();
    expect(sessions).toHaveLength(1);
    expect(sessions[0]?.['tokenHash']).toHaveLength(64);
    expect(JSON.stringify(sessions)).not.toContain(res.body.refreshToken);
  });

  it("refuse l'auto-attribution du rôle admin, staff ou organizer (422)", async () => {
    for (const role of ['admin', 'staff', 'organizer']) expect((await signup({ role })).status).toBe(422);
  });

  it("enregistre une demande de rôle organizer/staff en attente d'accord admin tout en créant un participant", async () => {
    const res = await signup({ requestedRole: 'organizer' });
    expect(res.status).toBe(201);
    expect(res.body.user).toMatchObject({ role: 'participant', requestedRole: 'organizer' });
  });

  it('supprime les champs inconnus (pas de mass assignment)', async () => {
    const res = await signup({ isActive: false, _id: '507f1f77bcf86cd799439011', passwordHash: 'x' });
    expect(res.status).toBe(201);
    expect(res.body.user.id).not.toBe('507f1f77bcf86cd799439011');
    expect(res.body.user.isActive).toBe(true);
  });

  it('rejette un mot de passe faible avec des détails par champ', async () => {
    const res = await signup({ password: 'court' });
    expect(res.status).toBe(422);
    expect(res.body.error.code).toBe('VALIDATION_ERROR');
    expect(res.body.error.details[0]).toMatchObject({ location: 'body', path: 'password' });
  });

  it('refuse un e-mail déjà utilisé (409)', async () => {
    await signup();
    const res = await signup();
    expect(res.status).toBe(409);
    expect(res.body.error.code).toBe('EMAIL_TAKEN');
  });
});

describe('connexion', () => {
  it('même réponse 401 pour un mauvais mot de passe et un e-mail inconnu', async () => {
    await signup();
    const wrong = await request(app).post(`${API}/auth/login`).send({ email: 'alice@test.local', password: 'Mauvais-mdp-123' });
    const unknown = await request(app).post(`${API}/auth/login`).send({ email: 'nobody@test.local', password: 'Mauvais-mdp-123' });
    expect(wrong.status).toBe(401);
    expect(unknown.status).toBe(401);
    expect(wrong.body.error.code).toBe('INVALID_CREDENTIALS');
    expect(wrong.body.error.message).toBe(unknown.body.error.message);
  });

  it('rejette une injection NoSQL ({"$ne": null}) par validation (422)', async () => {
    await signup();
    const res = await request(app).post(`${API}/auth/login`).send({ email: { $ne: null }, password: { $ne: null } });
    expect(res.status).toBe(422);
  });

  it('limite le brute-force par e-mail (429 au-delà du seuil)', async () => {
    const strict = createApp({ ...config, LOGIN_RATE_LIMIT_MAX: 3 });
    const attempt = () => request(strict).post(`${API}/auth/login`).send({ email: 'alice@test.local', password: 'Mauvais-mdp-123' });
    const codes: number[] = [];
    for (let i = 0; i < 5; i++) codes.push((await attempt()).status);
    expect(codes).toEqual([401, 401, 401, 429, 429]);
    const blocked = await attempt();
    expect(blocked.body.error.code).toBe('RATE_LIMITED');
  });
});

describe('jeton d\'accès', () => {
  it('exige un jeton valide', async () => {
    const user = await createUser('participant');
    expect((await request(app).get(`${API}/auth/me`)).status).toBe(401);
    expect((await request(app).get(`${API}/auth/me`).set(auth(user.token + 'x'))).status).toBe(401);
    expect((await request(app).get(`${API}/auth/me`).set(auth(user.token))).status).toBe(200);
  });

  const claims = (id: string) => ({ subject: id, issuer: 'eventpass-api', audience: 'eventpass-app' });

  it('refuse un jeton expiré, signé avec un autre secret, ou avec alg=none', async () => {
    const user = await createUser('participant');
    const expired = jwt.sign({ role: 'participant' }, config.JWT_ACCESS_SECRET, { ...claims(user.id), expiresIn: -10 });
    const foreign = jwt.sign({ role: 'admin' }, 'un-autre-secret-un-autre-secret-123456', { ...claims(user.id), expiresIn: 60 });
    const none = jwt.sign({ role: 'admin' }, '', { ...claims(user.id), algorithm: 'none' });
    for (const token of [expired, foreign, none]) {
      const res = await request(app).get(`${API}/auth/me`).set(auth(token));
      expect(res.status).toBe(401);
      expect(res.body.error.code).toBe('TOKEN_INVALID');
    }
  });

  it('un compte désactivé perd immédiatement son accès', async () => {
    const admin = await createUser('admin');
    const user = await createUser('participant');
    expect((await request(app).get(`${API}/auth/me`).set(auth(user.token))).status).toBe(200);
    const res = await request(app).patch(`${API}/admin/users/${user.id}`).set(auth(admin.token)).send({ isActive: false });
    expect(res.status).toBe(200);
    expect((await request(app).get(`${API}/auth/me`).set(auth(user.token))).status).toBe(401);
    expect((await request(app).post(`${API}/auth/refresh`).send({ refreshToken: user.refreshToken })).status).toBe(401);
  });
});

describe('rotation du jeton de rafraîchissement', () => {
  it('émet un nouveau jeton à chaque refresh et détecte la réutilisation (révoque toute la famille)', async () => {
    const user = await createUser('participant');
    const first = await request(app).post(`${API}/auth/refresh`).send({ refreshToken: user.refreshToken });
    expect(first.status).toBe(200);
    expect(first.body.refreshToken).not.toBe(user.refreshToken);

    const replay = await request(app).post(`${API}/auth/refresh`).send({ refreshToken: user.refreshToken });
    expect(replay.status).toBe(401);
    expect(replay.body.error.code).toBe('REFRESH_INVALID');

    // le jeton légitime de la même famille est révoqué à son tour
    const afterTheft = await request(app).post(`${API}/auth/refresh`).send({ refreshToken: first.body.refreshToken });
    expect(afterTheft.status).toBe(401);
  });

  it('de deux refresh simultanés avec le même jeton, un seul réussit', async () => {
    const user = await createUser('participant');
    const send = () => request(app).post(`${API}/auth/refresh`).send({ refreshToken: user.refreshToken });
    const statuses = (await Promise.all([send(), send()])).map((r) => r.status);
    expect(statuses.filter((s) => s === 200)).toHaveLength(1);
  });

  it('la déconnexion révoque la session', async () => {
    const user = await createUser('participant');
    expect((await request(app).post(`${API}/auth/logout`).send({ refreshToken: user.refreshToken })).status).toBe(204);
    expect((await request(app).post(`${API}/auth/refresh`).send({ refreshToken: user.refreshToken })).status).toBe(401);
  });

  it('logout-all révoque toutes les sessions', async () => {
    const user = await createUser('participant');
    const second = await request(app).post(`${API}/auth/login`).send({ email: user.email, password: PASSWORD });
    expect((await request(app).post(`${API}/auth/logout-all`).set(auth(user.token))).status).toBe(204);
    for (const refreshToken of [user.refreshToken, second.body.refreshToken]) {
      expect((await request(app).post(`${API}/auth/refresh`).send({ refreshToken })).status).toBe(401);
    }
  });
});

describe('administration', () => {
  it('réservée aux admins ; un admin ne modifie pas son propre rôle', async () => {
    const admin = await createUser('admin');
    const user = await createUser('participant');
    expect((await request(app).get(`${API}/admin/users`).set(auth(user.token))).status).toBe(403);
    expect((await request(app).get(`${API}/admin/users`).set(auth(admin.token))).status).toBe(200);
    expect((await request(app).patch(`${API}/admin/users/${admin.id}`).set(auth(admin.token)).send({ role: 'participant' })).status).toBe(409);
    const promoted = await request(app).patch(`${API}/admin/users/${user.id}`).set(auth(admin.token)).send({ role: 'staff' });
    expect(promoted.body.user.role).toBe('staff');
  });
});
