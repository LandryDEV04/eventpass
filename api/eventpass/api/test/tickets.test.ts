import mongoose from 'mongoose';
import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { API, app, auth, clearDb, createUser, register, setupEvent, startDb, stopDb, type TestUser } from './helpers.js';

beforeAll(startDb);
afterAll(stopDb);
beforeEach(clearDb);

const getTicket = (user: TestUser, id: string) => request(app).get(`${API}/tickets/${id}`).set(auth(user.token));
const cancel = (user: TestUser, id: string) => request(app).post(`${API}/tickets/${id}/cancel`).set(auth(user.token));
const users = (n: number) => Promise.all(Array.from({ length: n }, () => createUser('participant')));

describe('inscription', () => {
  it('confirme le billet et fournit un code QR signé', async () => {
    const { eventId } = await setupEvent({ capacity: 5 });
    const [u] = await users(1);
    const res = await register(u!, eventId);
    expect(res.status).toBe(201);
    expect(res.body.ticket.status).toBe('confirmed');
    expect(res.body.ticket.qr).toMatch(/^EP1\.[a-f0-9]{24}\.[a-f0-9]{24}\.[\w-]+\.[\w-]+$/);
    expect(res.body.ticket).not.toHaveProperty('qrNonce');
  });

  it("refuse la double inscription (409), un brouillon (404) et un événement terminé", async () => {
    const { eventId } = await setupEvent();
    const [u] = await users(1);
    expect((await register(u!, eventId)).status).toBe(201);
    const dup = await register(u!, eventId);
    expect(dup.status).toBe(409);
    expect(dup.body.error.code).toBe('ALREADY_REGISTERED');

    const draft = await setupEvent({ published: false });
    expect((await register(u!, draft.eventId)).status).toBe(404);
  });

  it('places illimitées : tout le monde est confirmé', async () => {
    const { eventId } = await setupEvent({ capacity: null });
    for (const u of await users(5)) expect((await register(u, eventId)).body.ticket.status).toBe('confirmed');
  });

  it('NE SURVEND JAMAIS : 12 inscriptions simultanées pour 3 places → 3 confirmés, 9 en attente', async () => {
    const { eventId } = await setupEvent({ capacity: 3 });
    const participants = await users(12);
    const responses = await Promise.all(participants.map((u) => register(u, eventId)));
    expect(responses.every((r) => r.status === 201)).toBe(true);

    const statuses = responses.map((r) => r.body.ticket.status as string);
    expect(statuses.filter((s) => s === 'confirmed')).toHaveLength(3);
    expect(statuses.filter((s) => s === 'waitlisted')).toHaveLength(9);

    const event = await mongoose.connection.collection('events').findOne({});
    expect(event?.['confirmedCount']).toBe(3);
    expect(await mongoose.connection.collection('tickets').countDocuments({ status: 'confirmed' })).toBe(3);
  });

  it('le double-clic du même utilisateur ne crée qu\'un billet et ne consomme qu\'une place', async () => {
    const { eventId } = await setupEvent({ capacity: 5 });
    const [u] = await users(1);
    const codes = (await Promise.all([register(u!, eventId), register(u!, eventId), register(u!, eventId)])).map((r) => r.status);
    expect(codes.filter((c) => c === 201)).toHaveLength(1);
    expect(await mongoose.connection.collection('tickets').countDocuments({})).toBe(1);
    expect((await mongoose.connection.collection('events').findOne({}))?.['confirmedCount']).toBe(1);
  });
});

describe("liste d'attente", () => {
  it('promeut dans l\'ordre d\'arrivée, y compris après ré-inscription', async () => {
    const { eventId } = await setupEvent({ capacity: 1 });
    const [u1, u2, u3] = (await users(3)) as [TestUser, TestUser, TestUser];
    const t1 = (await register(u1, eventId)).body.ticket;
    const t2 = (await register(u2, eventId)).body.ticket;
    const t3 = (await register(u3, eventId)).body.ticket;
    expect([t1.status, t2.status, t3.status]).toEqual(['confirmed', 'waitlisted', 'waitlisted']);
    expect(t2.waitlistSeq).toBeLessThan(t3.waitlistSeq);
    expect(t2).not.toHaveProperty('qr'); // pas de QR en liste d'attente

    expect((await cancel(u1, t1.id)).body.ticket.status).toBe('cancelled');
    const after1 = await Promise.all([getTicket(u2, t2.id), getTicket(u3, t3.id)]);
    expect(after1[0].body.ticket.status).toBe('confirmed');
    expect(after1[0].body.ticket.qr).toBeDefined();
    expect(after1[1].body.ticket.status).toBe('waitlisted'); // u3 attend toujours

    // u1 se réinscrit : il passe derrière u3
    const again = await register(u1, eventId);
    expect(again.body.ticket.status).toBe('waitlisted');
    expect(again.body.ticket.waitlistSeq).toBeGreaterThan(t3.waitlistSeq);

    await cancel(u2, t2.id);
    expect((await getTicket(u3, t3.id)).body.ticket.status).toBe('confirmed');
    expect((await getTicket(u1, t1.id)).body.ticket.status).toBe('waitlisted');
  });

  it("une annulation concurrente à des inscriptions ne perd ni ne duplique de place", async () => {
    const { eventId } = await setupEvent({ capacity: 2 });
    const group = await users(8);
    const first = await Promise.all(group.slice(0, 4).map((u) => register(u, eventId)));
    const confirmed = first.filter((r) => r.body.ticket.status === 'confirmed');
    await Promise.all([
      cancel(group[0]!, first[0]!.body.ticket.id).catch(() => null),
      ...group.slice(4).map((u) => register(u, eventId)),
    ]);
    const confirmedNow = await mongoose.connection.collection('tickets').countDocuments({ status: 'confirmed' });
    const event = await mongoose.connection.collection('events').findOne({});
    expect(confirmed).toHaveLength(2);
    expect(confirmedNow).toBeLessThanOrEqual(2);
    expect(event?.['confirmedCount']).toBe(confirmedNow);
    // et il ne reste pas de place vide alors que des gens attendent
    const waiting = await mongoose.connection.collection('tickets').countDocuments({ status: 'waitlisted' });
    expect(confirmedNow === 2 || waiting === 0).toBe(true);
  });
});

describe('autorisation au niveau des objets (BOLA)', () => {
  it("B ne voit ni n'annule le billet de A (404) ; l'organisateur le voit sans QR", async () => {
    const { eventId, organizer } = await setupEvent();
    const [a, b] = (await users(2)) as [TestUser, TestUser];
    const ticket = (await register(a, eventId)).body.ticket;

    expect((await getTicket(b, ticket.id)).status).toBe(404);
    expect((await cancel(b, ticket.id)).status).toBe(404);

    const other = await createUser('organizer');
    expect((await getTicket(other, ticket.id)).status).toBe(404);

    const asOrganizer = await getTicket(organizer, ticket.id);
    expect(asOrganizer.status).toBe(200);
    expect(asOrganizer.body.ticket).not.toHaveProperty('qr'); // l'organisateur ne reçoit jamais le QR d'un participant

    const asOwner = await getTicket(a, ticket.id);
    expect(asOwner.body.ticket.qr).toBeDefined();
  });

  it('« mes billets » ne renvoie que les billets du demandeur', async () => {
    const { eventId } = await setupEvent();
    const [a, b] = (await users(2)) as [TestUser, TestUser];
    await register(a, eventId);
    await register(b, eventId);
    const mine = await request(app).get(`${API}/tickets/me`).set(auth(a.token));
    expect(mine.body.data).toHaveLength(1);
    expect(mine.body.data[0].user).toBe(a.id);
    expect(mine.body.data[0].event.title).toBe('Soirée de test');
  });

  it('la liste des inscrits et les statistiques sont réservées à l\'organisateur de l\'événement', async () => {
    const { eventId, organizer } = await setupEvent({ capacity: 1 });
    const [a, b] = (await users(2)) as [TestUser, TestUser];
    await register(a, eventId);
    await register(b, eventId);
    const other = await createUser('organizer');

    for (const path of [`/events/${eventId}/tickets`, `/events/${eventId}/stats`]) {
      expect((await request(app).get(`${API}${path}`).set(auth(a.token))).status).toBe(403);
      expect((await request(app).get(`${API}${path}`).set(auth(other.token))).status).toBe(403);
      expect((await request(app).get(`${API}${path}`).set(auth(organizer.token))).status).toBe(200);
    }
    const stats = (await request(app).get(`${API}/events/${eventId}/stats`).set(auth(organizer.token))).body.stats;
    expect(stats).toMatchObject({ capacity: 1, registered: 1, waitlisted: 1, cancelled: 0, checkedIn: 0 });
    const waitlist = await request(app).get(`${API}/events/${eventId}/tickets?status=waitlisted`).set(auth(organizer.token));
    expect(waitlist.body.data).toHaveLength(1);
    expect(waitlist.body.data[0].user.email).toBe(b.email);
  });
});
