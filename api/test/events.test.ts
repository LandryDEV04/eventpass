import request from 'supertest';
import { afterAll, beforeAll, beforeEach, describe, expect, it } from 'vitest';
import { API, app, auth, clearDb, createUser, inHours, register, setupEvent, startDb, stopDb } from './helpers.js';

beforeAll(startDb);
afterAll(stopDb);
beforeEach(clearDb);

describe('clubs : rôles et autorisation au niveau des objets', () => {
  it('seuls les organisateurs et admins créent un club', async () => {
    const participant = await createUser('participant');
    const organizer = await createUser('organizer');
    expect((await request(app).post(`${API}/clubs`).set(auth(participant.token)).send({ name: 'Club X' })).status).toBe(403);
    const ok = await request(app).post(`${API}/clubs`).set(auth(organizer.token)).send({ name: 'Club X' });
    expect(ok.status).toBe(201);
    expect(ok.body.club.owner).toBe(organizer.id);
  });

  it("l'organisateur B ne peut pas modifier le club de A (403) ; l'admin peut", async () => {
    const { club } = await setupEvent();
    const intruder = await createUser('organizer');
    const admin = await createUser('admin');
    const patch = (token: string) => request(app).patch(`${API}/clubs/${club.id}`).set(auth(token)).send({ description: 'piraté' });
    expect((await patch(intruder.token)).status).toBe(403);
    expect((await patch(admin.token)).status).toBe(200);
  });

  it('nom de club unique, sans tenir compte de la casse (409)', async () => {
    const org = await createUser('organizer');
    await request(app).post(`${API}/clubs`).set(auth(org.token)).send({ name: 'Club Info' });
    const dup = await request(app).post(`${API}/clubs`).set(auth(org.token)).send({ name: 'club info' });
    expect(dup.status).toBe(409);
    expect(dup.body.error.code).toBe('CLUB_NAME_TAKEN');
  });

  it('liste paginée avec recherche', async () => {
    const org = await createUser('organizer');
    for (const name of ['Club Robotique', 'Club Théâtre', 'Club Photo']) {
      await request(app).post(`${API}/clubs`).set(auth(org.token)).send({ name });
    }
    const page = await request(app).get(`${API}/clubs?limit=2`).set(auth(org.token));
    expect(page.body.data).toHaveLength(2);
    expect(page.body.meta).toMatchObject({ page: 1, limit: 2, total: 3, totalPages: 2 });
    const found = await request(app).get(`${API}/clubs?q=Robotique`).set(auth(org.token));
    expect(found.body.data).toHaveLength(1);
  });
});

describe('événements', () => {
  it("l'organisateur B ne peut pas créer d'événement dans le club de A (403)", async () => {
    const { club } = await setupEvent();
    const intruder = await createUser('organizer');
    const res = await request(app)
      .post(`${API}/events`)
      .set(auth(intruder.token))
      .send({ clubId: club.id, title: 'Intrus', location: 'Ailleurs', startsAt: inHours(5), endsAt: inHours(6) });
    expect(res.status).toBe(403);
  });

  it('un brouillon est invisible (404) pour un participant et absent de la liste publique', async () => {
    const { organizer, eventId } = await setupEvent({ published: false });
    const participant = await createUser('participant');
    expect((await request(app).get(`${API}/events/${eventId}`).set(auth(participant.token))).status).toBe(404);
    expect((await request(app).get(`${API}/events/${eventId}`).set(auth(organizer.token))).status).toBe(200);
    const list = await request(app).get(`${API}/events`).set(auth(participant.token));
    expect(list.body.data).toHaveLength(0);
    const mine = await request(app).get(`${API}/events?scope=managed`).set(auth(organizer.token));
    expect(mine.body.data).toHaveLength(1);
  });

  it('seul le propriétaire publie, modifie ou annule', async () => {
    const { eventId, organizer } = await setupEvent({ published: false });
    const other = await createUser('organizer');
    const participant = await createUser('participant');

    // Brouillon : un autre organisateur ne peut même pas en deviner l'existence (404) ; un participant est refusé par son rôle (403).
    expect((await request(app).post(`${API}/events/${eventId}/publish`).set(auth(other.token))).status).toBe(404);
    expect((await request(app).post(`${API}/events/${eventId}/publish`).set(auth(participant.token))).status).toBe(403);

    const pub = await request(app).post(`${API}/events/${eventId}/publish`).set(auth(organizer.token));
    expect(pub.body.event.status).toBe('published');
    expect((await request(app).post(`${API}/events/${eventId}/publish`).set(auth(organizer.token))).status).toBe(409);

    // Événement publié (donc visible) : l'autre organisateur reçoit 403 sur chaque action d'écriture.
    for (const token of [other.token, participant.token]) {
      expect((await request(app).post(`${API}/events/${eventId}/publish`).set(auth(token))).status).toBe(403);
      expect((await request(app).patch(`${API}/events/${eventId}`).set(auth(token)).send({ title: 'Piraté' })).status).toBe(403);
      expect((await request(app).post(`${API}/events/${eventId}/cancel`).set(auth(token))).status).toBe(403);
    }
  });

  it('valide les entrées : dates incohérentes, capacité invalide, champs inconnus supprimés', async () => {
    const { club, organizer } = await setupEvent();
    const post = (body: Record<string, unknown>) =>
      request(app)
        .post(`${API}/events`)
        .set(auth(organizer.token))
        .send({ clubId: club.id, title: 'Titre valide', location: 'Salle', startsAt: inHours(10), endsAt: inHours(12), ...body });
    expect((await post({ endsAt: inHours(9) })).status).toBe(422);
    expect((await post({ startsAt: new Date(Date.now() - 3_600_000).toISOString() })).status).toBe(422);
    expect((await post({ capacity: 0 })).status).toBe(422);
    expect((await post({ capacity: 'beaucoup' })).status).toBe(422);
    expect((await post({ startsAt: '12/05/2026' })).status).toBe(422);
    const ok = await post({ status: 'published', confirmedCount: 99, organizer: 'x' });
    expect(ok.status).toBe(201);
    expect(ok.body.event.status).toBe('draft'); // status et compteurs ne se définissent pas à la création
    expect(ok.body.event.confirmedCount).toBe(0);
  });

  it('pagination plafonnée, filtre texte et filtre par club', async () => {
    const { organizer, club } = await setupEvent({ title: 'Hackathon BIT' });
    for (const title of ['Soirée cinéma', 'Tournoi de football']) {
      const r = await request(app).post(`${API}/events`).set(auth(organizer.token))
        .send({ clubId: club.id, title, location: 'Campus', startsAt: inHours(30), endsAt: inHours(33) });
      await request(app).post(`${API}/events/${r.body.event.id}/publish`).set(auth(organizer.token));
    }
    const p = await createUser('participant');
    expect((await request(app).get(`${API}/events?limit=500`).set(auth(p.token))).status).toBe(422);
    expect((await request(app).get(`${API}/events?page=0`).set(auth(p.token))).status).toBe(422);
    const first = await request(app).get(`${API}/events?limit=2`).set(auth(p.token));
    expect(first.body.data).toHaveLength(2);
    expect(first.body.meta).toMatchObject({ total: 3, totalPages: 2 });
    const search = await request(app).get(`${API}/events?q=Hackathon`).set(auth(p.token));
    expect(search.body.data.map((e: { title: string }) => e.title)).toEqual(['Hackathon BIT']);
    const byClub = await request(app).get(`${API}/events?clubId=${club.id}`).set(auth(p.token));
    expect(byClub.body.meta.total).toBe(3);
    expect((await request(app).get(`${API}/events/pas-un-id`).set(auth(p.token))).status).toBe(422);
  });

  it('un participant ne voit pas les compteurs internes ni le personnel ; l\'organisateur oui', async () => {
    const { eventId, organizer } = await setupEvent({ capacity: 10 });
    const p = await createUser('participant');
    const asParticipant = (await request(app).get(`${API}/events/${eventId}`).set(auth(p.token))).body.event;
    expect(asParticipant.seatsLeft).toBe(10);
    expect(asParticipant).not.toHaveProperty('confirmedCount');
    expect(asParticipant).not.toHaveProperty('staff');
    const asOrganizer = (await request(app).get(`${API}/events/${eventId}`).set(auth(organizer.token))).body.event;
    expect(asOrganizer).toHaveProperty('confirmedCount', 0);
  });

  it('la capacité ne peut pas descendre sous les places confirmées (409)', async () => {
    const { eventId, organizer } = await setupEvent({ capacity: 3 });
    for (let i = 0; i < 3; i++) await register(await createUser('participant'), eventId);
    const patch = (capacity: number) => request(app).patch(`${API}/events/${eventId}`).set(auth(organizer.token)).send({ capacity });
    const low = await patch(2);
    expect(low.status).toBe(409);
    expect(low.body.error.code).toBe('CAPACITY_BELOW_CONFIRMED');
    expect((await patch(3)).status).toBe(200);
  });

  it("annuler l'événement annule tous les billets et ferme les inscriptions", async () => {
    const { eventId, organizer } = await setupEvent({ capacity: 1 });
    const a = await createUser('participant');
    const b = await createUser('participant');
    await register(a, eventId);
    await register(b, eventId);
    expect((await request(app).post(`${API}/events/${eventId}/cancel`).set(auth(organizer.token))).status).toBe(200);
    const list = await request(app).get(`${API}/tickets/me`).set(auth(a.token));
    expect(list.body.data[0].status).toBe('cancelled');
    expect((await register(await createUser('participant'), eventId)).status).toBe(404);
    expect((await request(app).patch(`${API}/events/${eventId}`).set(auth(organizer.token)).send({ title: 'Nouveau titre' })).status).toBe(409);
  });
});
