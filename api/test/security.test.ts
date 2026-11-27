import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { loadConfig } from '../src/config.js';
import { newNonce, signQr, verifyQr } from '../src/lib/qr.js';
import { API, app, startDb, stopDb } from './helpers.js';

beforeAll(startDb);
afterAll(stopDb);

describe('en-têtes et format d\'erreur', () => {
  it('helmet actif, pas de x-powered-by, pas de CORS ouvert', async () => {
    const res = await request(app).get('/health').set('Origin', 'https://evil.example');
    expect(res.status).toBe(200);
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['strict-transport-security']).toBeDefined();
    expect(res.headers['x-powered-by']).toBeUndefined();
    expect(res.headers['access-control-allow-origin']).toBeUndefined();
    expect(res.headers['x-request-id']).toBeDefined();
  });

  it('toutes les erreurs ont le même format { error: { code, message, requestId } }', async () => {
    const unknown = await request(app).get(`${API}/nimporte-quoi`);
    expect(unknown.status).toBe(404);
    expect(unknown.body.error).toMatchObject({ code: 'ROUTE_NOT_FOUND', requestId: unknown.headers['x-request-id'] });
    const noAuth = await request(app).get(`${API}/events`);
    expect(noAuth.status).toBe(401);
    expect(Object.keys(noAuth.body)).toEqual(['error']);
  });

  it('JSON invalide → 400, corps trop gros → 413, sans fuite de détails internes', async () => {
    const bad = await request(app).post(`${API}/auth/login`).set('Content-Type', 'application/json').send('{"email": ');
    expect(bad.status).toBe(400);
    expect(bad.body.error.code).toBe('INVALID_JSON');
    const big = await request(app).post(`${API}/auth/login`).send({ email: 'a@b.co', password: 'x'.repeat(40_000) });
    expect(big.status).toBe(413);
    expect(JSON.stringify(bad.body)).not.toMatch(/node_modules|at \w+ \(/);
  });

  it('toutes les routes métier exigent une authentification', async () => {
    const protectedRoutes: [string, string][] = [
      ['get', '/clubs'], ['post', '/clubs'], ['get', '/events'], ['post', '/events'], ['get', '/events/507f1f77bcf86cd799439011'],
      ['post', '/events/507f1f77bcf86cd799439011/tickets'], ['get', '/tickets/me'], ['post', '/checkins'],
      ['post', '/events/507f1f77bcf86cd799439011/checkins/sync'], ['get', '/admin/users'],
    ];
    for (const [method, path] of protectedRoutes) {
      const res = await (request(app) as unknown as Record<string, (p: string) => request.Test>)[method]!(`${API}${path}`);
      expect(res.status, `${method} ${path}`).toBe(401);
    }
  });
});

describe('QR signé (unitaire)', () => {
  const ev = 'a'.repeat(24);
  const tk = 'b'.repeat(24);

  it('aller-retour valide', () => {
    const nonce = newNonce();
    expect(verifyQr(signQr(ev, tk, nonce))).toEqual({ eventId: ev, ticketId: tk, nonce });
  });

  it('rejette toute modification (événement, billet, nonce, signature, version, secret)', () => {
    const nonce = newNonce();
    const qr = signQr(ev, tk, nonce);
    const [v, e, t, n, s] = qr.split('.') as [string, string, string, string, string];
    const variants = [
      [v, 'c'.repeat(24), t, n, s], [v, e, 'c'.repeat(24), n, s], [v, e, t, newNonce(), s],
      [v, e, t, n, s.slice(0, -1) + (s.endsWith('A') ? 'B' : 'A')], ['EP2', e, t, n, s],
    ].map((p) => p.join('.'));
    for (const bad of [...variants, 'EP1.x.y.z', '', qr + '.extra']) expect(() => verifyQr(bad)).toThrow();
    expect(() => verifyQr(qr, 'autre-secret-autre-secret-autre-secret-1')).toThrow();
  });
});

describe('configuration (unitaire)', () => {
  const ok = { MONGODB_URI: 'mongodb://x', JWT_ACCESS_SECRET: 'a'.repeat(40), QR_SECRET: 'b'.repeat(40) };

  it('accepte une configuration valide et applique les valeurs par défaut', () => {
    expect(loadConfig(ok)).toMatchObject({ PORT: 3000, ACCESS_TOKEN_TTL_MINUTES: 15, corsOrigins: [] });
  });

  it('échoue au démarrage sans secrets, avec des secrets courts ou identiques — sans jamais afficher leur valeur', () => {
    expect(() => loadConfig({ MONGODB_URI: 'mongodb://x' })).toThrow(/JWT_ACCESS_SECRET/);
    expect(() => loadConfig({ ...ok, QR_SECRET: 'court' })).toThrow(/QR_SECRET/);
    expect(() => loadConfig({ ...ok, QR_SECRET: ok.JWT_ACCESS_SECRET })).toThrow(/différent/);
    try {
      loadConfig({ ...ok, QR_SECRET: 'court-secret-visible?' });
    } catch (e) {
      expect(String(e)).not.toContain('court-secret-visible?');
    }
  });

  it("interdit les secrets d'exemple en production", () => {
    const placeholder = { ...ok, NODE_ENV: 'production', JWT_ACCESS_SECRET: 'change-me-change-me-change-me-change-me' };
    expect(() => loadConfig(placeholder)).toThrow(/production/);
  });
});
