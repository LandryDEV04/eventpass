import { conflict, forbidden, notFound } from '../../lib/errors.js';
import { pageMeta } from '../../lib/schemas.js';
import type { Role } from '../users/user.model.js';
import type { CreateClubInput, ListClubsQuery, UpdateClubInput } from './club.schemas.js';
import { Club, type ClubDoc } from './club.model.js';

interface Actor {
  id: string;
  role: Role;
}

export const canManageClub = (actor: Actor, club: Pick<ClubDoc, 'owner'>): boolean =>
  actor.role === 'admin' || String(club.owner) === actor.id;

export async function listClubs({ page, limit, q }: ListClubsQuery) {
  const filter = q ? { $text: { $search: q } } : {};
  const [data, total] = await Promise.all([
    Club.find(filter).sort({ name: 1 }).skip((page - 1) * limit).limit(limit),
    Club.countDocuments(filter),
  ]);
  return { data, meta: pageMeta(page, limit, total) };
}

export async function getClub(id: string) {
  const club = await Club.findById(id);
  if (!club) throw notFound('Club introuvable');
  return club;
}

export async function createClub(actor: Actor, input: CreateClubInput) {
  try {
    return await Club.create({ ...input, owner: actor.id });
  } catch (err) {
    if ((err as { code?: number }).code === 11000) throw conflict('CLUB_NAME_TAKEN', 'Un club porte déjà ce nom');
    throw err;
  }
}

export async function updateClub(actor: Actor, id: string, input: UpdateClubInput) {
  const club = await getClub(id);
  if (!canManageClub(actor, club)) throw forbidden('Seul le propriétaire du club peut le modifier');
  club.set(input);
  try {
    return await club.save();
  } catch (err) {
    if ((err as { code?: number }).code === 11000) throw conflict('CLUB_NAME_TAKEN', 'Un club porte déjà ce nom');
    throw err;
  }
}
