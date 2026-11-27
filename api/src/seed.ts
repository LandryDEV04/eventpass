/**
 * Données de démonstration : comptes de test pour chaque rôle, clubs, événements, billets.
 *   npm run seed            (ajoute si absent)
 *   npm run seed -- --reset (vide les collections avant)
 * En production : refusé sauf ALLOW_SEED=true (pour la démonstration de soutenance).
 */
import mongoose from 'mongoose';
import { config } from './config.js';
import { connectDb, disconnectDb } from './db.js';
import { hashPassword } from './lib/password.js';
import { Club } from './modules/clubs/club.model.js';
import { Event } from './modules/events/event.model.js';
import { registerForEvent } from './modules/tickets/ticket.service.js';
import { User, type Role } from './modules/users/user.model.js';

if (config.NODE_ENV === 'production' && process.env['ALLOW_SEED'] !== 'true') {
  throw new Error('Seed refusé en production (définir ALLOW_SEED=true pour une démonstration).');
}

export const DEMO_PASSWORD = 'EventPass#2026';
const day = (d: number, hour = 18) => new Date(new Date().setHours(hour, 0, 0, 0) + d * 86_400_000);

await connectDb(config.MONGODB_URI);
if (process.argv.includes('--reset')) {
  await Promise.all(Object.values(mongoose.connection.collections).map((c) => c.deleteMany({})));
}

const passwordHash = await hashPassword(DEMO_PASSWORD);
const accounts: [string, string, Role][] = [
  ['admin@eventpass.test', 'Admin EventPass', 'admin'],
  ['organisateur1@eventpass.test', 'Awa Ouédraogo', 'organizer'],
  ['organisateur2@eventpass.test', 'Karim Sawadogo', 'organizer'],
  ['staff1@eventpass.test', 'Issa Compaoré (entrée)', 'staff'],
  ['alice@eventpass.test', 'Alice Traoré', 'participant'],
  ['bob@eventpass.test', 'Bob Kaboré', 'participant'],
  ['chloe@eventpass.test', 'Chloé Zongo', 'participant'],
  ['david@eventpass.test', 'David Ilboudo', 'participant'],
  ['esther@eventpass.test', 'Esther Nikiéma', 'participant'],
];
const users: Record<string, InstanceType<typeof User>> = {};
for (const [email, name, role] of accounts) {
  users[email] =
    (await User.findOne({ email })) ?? (await User.create({ email, name, role, passwordHash }));
}
const u = (email: string) => users[`${email}@eventpass.test`]!;

const infoClub = (await Club.findOne({ name: 'Club Informatique BIT' })) ??
  (await Club.create({ name: 'Club Informatique BIT', description: 'Hackathons, conférences et ateliers de code.', owner: u('organisateur1')._id }));
const artsClub = (await Club.findOne({ name: 'Club Arts & Culture' })) ??
  (await Club.create({ name: 'Club Arts & Culture', description: 'Concerts, théâtre et expositions sur le campus.', owner: u('organisateur2')._id }));

if ((await Event.countDocuments()) === 0) {
  const base = { staff: [u('staff1')._id] };
  const [nuit, hackathon, concert] = await Event.create([
    { ...base, club: infoClub._id, organizer: infoClub.owner, title: "Nuit de l'informatique", description: 'Soirée talks + pizza. Places limitées.', location: 'Amphi A', startsAt: day(7), endsAt: day(7, 23), capacity: 3, status: 'published' },
    { ...base, club: infoClub._id, organizer: infoClub.owner, title: 'Hackathon BIT 2026', description: '24 h pour construire une app mobile.', location: 'Laboratoire 2', startsAt: day(14, 9), endsAt: day(15, 9), capacity: 100, status: 'published' },
    { ...base, club: artsClub._id, organizer: artsClub.owner, title: 'Concert de fin de semestre', description: 'Entrée libre.', location: 'Cour centrale', startsAt: day(10, 19), endsAt: day(10, 22), capacity: null, status: 'published' },
    { club: artsClub._id, organizer: artsClub.owner, title: 'Journée portes ouvertes (brouillon)', location: 'Campus', startsAt: day(30, 9), endsAt: day(30, 16), capacity: 200, status: 'draft' },
  ]);
  // Inscriptions via le service métier : les compteurs et la liste d'attente restent cohérents.
  for (const name of ['alice', 'bob', 'chloe', 'david', 'esther']) {
    const user = u(name);
    await registerForEvent({ id: String(user._id), role: user.role }, String(nuit!._id)); // 3 confirmés, 2 en attente
  }
  await registerForEvent({ id: String(u('alice')._id), role: 'participant' }, String(hackathon!._id));
  await registerForEvent({ id: String(u('bob')._id), role: 'participant' }, String(concert!._id));
}

console.log(`\nDonnées de démonstration prêtes. Mot de passe de tous les comptes : ${DEMO_PASSWORD}`);
for (const [email, , role] of accounts) console.log(`  ${role.padEnd(12)} ${email}`);
await disconnectDb();
