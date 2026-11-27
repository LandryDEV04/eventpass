import mongoose from 'mongoose';
import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { signQr } from '../src/lib/qr.js';
import { API, app, auth, clearDb, createUser, register, setupEvent, startDb, stopDb, type TestUser } from './helpers.js';

beforeAll(startDb);
afterAll(stopDb);
beforeEach(clearDb);

const scan = (user: TestUser, payload: string) => request(app).post(`${API}/checkins`).set(auth(user.token)).send({ payload });

/** Événement + personnel affecté + n participants avec un billet confirmé. */
async function scenario(attendees = 1) {
  const ctx = await setupEvent({ capacity: 50 });
  const staff = await createUser('staff');
  const assign = await request(app).post(`${API}/events/${ctx.eventId}/staff`).set(auth(ctx.organizer.token)).send({ email: staff.email });
  expect(assign.status).toBe(200);
  const participants: TestUser[] = [];
  const tickets: { id: string; qr: string }[] = [];
  for (let i = 0; i < attendees; i++) {
    const p = await createUser('participant');
    participants.push(p);
    tickets.push((await register(p, ctx.eventId)).body.ticket);
  }
  return { ...ctx, staff, participants, tickets };
}

describe('validation à l\'entrée', () => {
  it('valide un billet une seule fois (le 2e scan est refusé avec la date du 1er)', async () => {
    const { staff, tickets, participants } = await scenario();
    const first = await scan(staff, tickets[0]!.qr);
    expect(first.status).toBe(200);
    expect(first.body).toMatchObject({ valid: true, holder: { name: participants[0]!.name } });

    const second = await scan(staff, tickets[0]!.qr);
    expect(second.status).toBe(409);
    expect(second.body.error.code).toBe('TICKET_ALREADY_USED');
    expect(second.body.error.details.usedAt).toBeDefined();
  });

  it('de 6 scans simultanés du même billet, un seul réussit', async () => {
    const { staff, tickets } = await scenario();
    const codes = (await Promise.all(Array.from({ length: 6 }, () => scan(staff, tickets[0]!.qr)))).map((r) => r.status);
    expect(codes.filter((c) => c === 200)).toHaveLength(1);
    expect(codes.filter((c) => c === 409)).toHaveLength(5);
    expect(await mongoose.connection.collection('checkins').countDocuments({})).toBe(1);
  });

  it('refuse les QR falsifiés, modifiés ou signés avec un autre secret (422, sans accès base)', async () => {
    const { staff, tickets, eventId } = await scenario();
    const qr = tickets[0]!.qr;
    const [, , ticketId] = qr.split('.');
    const forged = [
      qr.slice(0, -2) + (qr.endsWith('AA') ? 'BB' : 'AA'), // signature altérée
      qr.replace(/\.[^.]+$/, '.' + 'A'.repeat(43)), // signature inventée
      signQr(eventId, ticketId!, 'bm9uY2Utbm9uY2Utbm9uY2U', 'un-autre-secret-un-autre-secret-123456'),
      'x'.repeat(40),
      qr.replace(eventId, 'f'.repeat(24)), // QR rattaché à un autre événement
    ];
    for (const payload of forged) {
      const res = await scan(staff, payload);
      expect(res.status).toBe(422);
      expect(res.body.error.code).toBe('QR_INVALID');
    }
    expect(await mongoose.connection.collection('checkins').countDocuments({})).toBe(0);
  });

  it('refuse un billet annulé, et un ancien QR après ré-inscription (nonce renouvelé)', async () => {
    const { staff, participants, tickets, eventId } = await scenario();
    const p = participants[0]!;
    const oldQr = tickets[0]!.qr;
    await request(app).post(`${API}/tickets/${tickets[0]!.id}/cancel`).set(auth(p.token));
    const cancelled = await scan(staff, oldQr);
    expect(cancelled.status).toBe(409);
    expect(cancelled.body.error.code).toBe('TICKET_NOT_VALID');

    const fresh = (await register(p, eventId)).body.ticket;
    expect(fresh.qr).not.toBe(oldQr);
    const stale = await scan(staff, oldQr);
    expect(stale.body.error.code).toBe('QR_SUPERSEDED');
    expect((await scan(staff, fresh.qr)).status).toBe(200);
  });

  it("seul le personnel affecté, l'organisateur ou un admin peut scanner", async () => {
    const { staff, organizer, tickets } = await scenario(3);
    const otherStaff = await createUser('staff');
    const participant = await createUser('participant');
    const otherOrganizer = await createUser('organizer');
    expect((await scan(participant, tickets[0]!.qr)).status).toBe(403); // rôle
    expect((await scan(otherStaff, tickets[0]!.qr)).status).toBe(403); // staff non affecté
    expect((await scan(otherOrganizer, tickets[0]!.qr)).status).toBe(403); // organisateur d'un autre club
    expect((await scan(staff, tickets[0]!.qr)).status).toBe(200);
    expect((await scan(organizer, tickets[1]!.qr)).status).toBe(200);
  });

  it("l'affectation du personnel exige un compte staff existant", async () => {
    const { organizer, eventId, participants } = await scenario();
    const res = await request(app).post(`${API}/events/${eventId}/staff`).set(auth(organizer.token)).send({ email: participants[0]!.email });
    expect(res.status).toBe(404);
    expect(res.body.error.code).toBe('STAFF_NOT_FOUND');
  });

  it('un événement annulé ne valide plus aucun billet', async () => {
    const { staff, organizer, tickets, eventId } = await scenario();
    await request(app).post(`${API}/events/${eventId}/cancel`).set(auth(organizer.token));
    expect((await scan(staff, tickets[0]!.qr)).status).toBe(409);
  });
});

describe('validation hors ligne + synchronisation (outbox)', () => {
  const sync = (user: TestUser, eventId: string, scans: unknown[]) =>
    request(app).post(`${API}/events/${eventId}/checkins/sync`).set(auth(user.token)).send({ scans });
  const scannedAt = () => new Date(Date.now() - 60_000).toISOString();

  it('traite un lot, est idempotent au rejeu, et rapporte chaque rejet', async () => {
    const { staff, tickets, eventId, organizer } = await scenario(3);
    const batch = [
      { clientOpId: 'op-00000001', payload: tickets[0]!.qr, scannedAt: scannedAt() },
      { clientOpId: 'op-00000002', payload: tickets[1]!.qr, scannedAt: scannedAt() },
      { clientOpId: 'op-00000003', payload: 'x'.repeat(40), scannedAt: scannedAt() },
      { clientOpId: 'op-00000004', payload: tickets[0]!.qr, scannedAt: scannedAt() }, // même billet scanné deux fois
      { clientOpId: 'op-00000005', payload: tickets[2]!.qr, scannedAt: new Date(Date.now() + 3_600_000).toISOString() }, // horloge dans le futur
    ];
    const res = await sync(staff, eventId, batch);
    expect(res.status).toBe(200);
    const byId = Object.fromEntries(res.body.results.map((r: { clientOpId: string }) => [r.clientOpId, r]));
    expect(byId['op-00000001'].status).toBe('accepted');
    expect(byId['op-00000002'].status).toBe('accepted');
    expect(byId['op-00000003']).toMatchObject({ status: 'rejected', code: 'QR_INVALID' });
    expect(byId['op-00000004']).toMatchObject({ status: 'rejected', code: 'TICKET_ALREADY_USED' });
    expect(byId['op-00000005']).toMatchObject({ status: 'rejected', code: 'INVALID_TIMESTAMP' });

    // l'appli rejoue le même lot (réponse perdue) : aucun effet de bord
    const replay = await sync(staff, eventId, batch.slice(0, 2));
    expect(replay.body.results.map((r: { status: string }) => r.status)).toEqual(['already_synced', 'already_synced']);

    const stats = await request(app).get(`${API}/events/${eventId}/stats`).set(auth(organizer.token));
    expect(stats.body.stats).toMatchObject({ registered: 3, checkedIn: 2 });
    const offline = await mongoose.connection.collection('checkins').countDocuments({ mode: 'offline' });
    expect(offline).toBe(2);
  });

  it("refuse la synchronisation d'un billet d'un autre événement et d'un scanneur non affecté", async () => {
    const a = await scenario(1);
    const b = await scenario(1);
    const wrongEvent = await sync(a.staff, a.eventId, [{ clientOpId: 'op-aaaaaaaa', payload: b.tickets[0]!.qr, scannedAt: scannedAt() }]);
    expect(wrongEvent.body.results[0]).toMatchObject({ status: 'rejected', code: 'EVENT_MISMATCH' });
    expect((await sync(b.staff, a.eventId, [{ clientOpId: 'op-bbbbbbbb', payload: a.tickets[0]!.qr, scannedAt: scannedAt() }])).status).toBe(403);
  });

  it('valide le lot : taille maximale et format des identifiants', async () => {
    const { staff, eventId, tickets } = await scenario();
    expect((await sync(staff, eventId, [])).status).toBe(422);
    const many = Array.from({ length: 101 }, (_, i) => ({ clientOpId: `op-${String(i).padStart(8, '0')}`, payload: tickets[0]!.qr, scannedAt: scannedAt() }));
    expect((await sync(staff, eventId, many)).status).toBe(422);
    expect((await sync(staff, eventId, [{ clientOpId: 'a b', payload: tickets[0]!.qr, scannedAt: scannedAt() }])).status).toBe(422);
  });

  it('la liste des passages est réservée au personnel affecté / organisateur', async () => {
    const { staff, tickets, eventId, participants } = await scenario();
    await scan(staff, tickets[0]!.qr);
    expect((await request(app).get(`${API}/events/${eventId}/checkins`).set(auth(participants[0]!.token))).status).toBe(403);
    const list = await request(app).get(`${API}/events/${eventId}/checkins`).set(auth(staff.token));
    expect(list.status).toBe(200);
    expect(list.body.meta.total).toBe(1);
  });
});
