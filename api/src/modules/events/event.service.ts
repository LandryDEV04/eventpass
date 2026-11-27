import { Types } from 'mongoose';
import { conflict, forbidden, notFound, unprocessable } from '../../lib/errors.js';
import { pageMeta } from '../../lib/schemas.js';
import { CheckIn } from '../checkins/checkin.model.js';
import { Club } from '../clubs/club.model.js';
import { canManageClub } from '../clubs/club.service.js';
import { promoteWaitlist } from '../tickets/seats.js';
import { Ticket } from '../tickets/ticket.model.js';
import { User, type Role } from '../users/user.model.js';
import { Event, type EventDoc } from './event.model.js';
import type { CreateEventInput, ListEventsQuery, UpdateEventInput } from './event.schemas.js';

interface Actor {
  id: string;
  role: Role;
}

/** Organisateur du club (ou admin). */
export const canManageEvent = (actor: Actor, event: Pick<EventDoc, 'organizer'>): boolean =>
  actor.role === 'admin' || String(event.organizer) === actor.id;

/** Personnel affecté à l'événement, ou organisateur / admin : peut scanner les billets. */
export const canScanEvent = (actor: Actor, event: Pick<EventDoc, 'organizer' | 'staff'>): boolean =>
  canManageEvent(actor, event) || (actor.role === 'staff' && event.staff.some((s) => String(s) === actor.id));

/** Vue publique ou gestionnaire : les compteurs internes et la liste du personnel ne sortent jamais pour un simple participant. */
export function eventView(e: EventDoc, canManage: boolean) {
  const base = {
    id: String(e._id),
    club: String(e.club),
    title: e.title,
    description: e.description,
    location: e.location,
    startsAt: e.startsAt,
    endsAt: e.endsAt,
    capacity: e.capacity,
    seatsLeft: e.capacity === null ? null : Math.max(0, e.capacity - e.confirmedCount),
    status: e.status,
    createdAt: e.createdAt,
  };
  return canManage ? { ...base, organizer: String(e.organizer), confirmedCount: e.confirmedCount, staff: e.staff.map(String) } : base;
}

/** Charge un événement visible par l'acteur. Un brouillon est introuvable (404) pour les non-gestionnaires. */
export async function getVisibleEvent(actor: Actor, id: string): Promise<EventDoc> {
  const event = await Event.findById(id);
  if (!event || (event.status === 'draft' && !canManageEvent(actor, event))) throw notFound('Événement introuvable');
  return event;
}

export async function getManagedEvent(actor: Actor, id: string): Promise<EventDoc> {
  const event = await getVisibleEvent(actor, id);
  if (!canManageEvent(actor, event)) throw forbidden("Réservé à l'organisateur de l'événement");
  return event;
}

export async function listEvents(actor: Actor, q: ListEventsQuery) {
  const scope = q.scope ?? 'public';
  const now = new Date();
  const filter: Record<string, unknown> = {};

  if (scope === 'managed') {
    if (actor.role !== 'organizer' && actor.role !== 'admin') throw forbidden('Réservé aux organisateurs');
    if (actor.role === 'organizer') filter['organizer'] = actor.id;
    if (q.status) filter['status'] = q.status;
  } else if (scope === 'assigned') {
    if (actor.role !== 'staff' && actor.role !== 'admin') throw forbidden('Réservé au personnel');
    if (actor.role === 'staff') filter['staff'] = actor.id;
    filter['status'] = 'published';
  } else {
    filter['status'] = 'published';
  }

  if (q.q) filter['$text'] = { $search: q.q };
  if (q.clubId) filter['club'] = q.clubId;
  if (q.from || q.to) {
    filter['startsAt'] = { ...(q.from && { $gte: q.from }), ...(q.to && { $lte: q.to }) };
  } else if (scope !== 'managed' && !q.includePast) {
    filter['endsAt'] = { $gte: now }; // par défaut : événements à venir ou en cours
  }

  const [events, total] = await Promise.all([
    Event.find(filter).sort({ startsAt: 1, _id: 1 }).skip((q.page - 1) * q.limit).limit(q.limit),
    Event.countDocuments(filter),
  ]);
  return { data: events.map((e) => eventView(e, canManageEvent(actor, e))), meta: pageMeta(q.page, q.limit, total) };
}

export async function createEvent(actor: Actor, input: CreateEventInput) {
  const club = await Club.findById(input.clubId);
  if (!club) throw notFound('Club introuvable');
  if (!canManageClub(actor, club)) throw forbidden('Vous ne pouvez créer des événements que pour vos propres clubs');
  const { clubId, ...fields } = input;
  return Event.create({ ...fields, club: clubId, organizer: club.owner, status: 'draft' });
}

export async function updateEvent(actor: Actor, id: string, input: UpdateEventInput) {
  const event = await getManagedEvent(actor, id);
  if (event.status === 'cancelled') throw conflict('EVENT_CANCELLED', 'Un événement annulé ne peut plus être modifié');

  const startsAt = input.startsAt ?? event.startsAt;
  const endsAt = input.endsAt ?? event.endsAt;
  if (endsAt <= startsAt) throw unprocessable('VALIDATION_ERROR', 'Données invalides', [{ location: 'body', path: 'endsAt', message: 'doit être postérieure à startsAt' }]);

  // On ne peut pas passer sous le nombre de places déjà confirmées (condition vérifiée dans la requête elle-même).
  const filter: Record<string, unknown> = { _id: id, status: { $ne: 'cancelled' } };
  if (typeof input.capacity === 'number') filter['confirmedCount'] = { $lte: input.capacity };

  const updated = await Event.findOneAndUpdate(filter, { $set: input }, { returnDocument: 'after', runValidators: true });
  if (!updated) throw conflict('CAPACITY_BELOW_CONFIRMED', 'La capacité ne peut pas être inférieure au nombre de places déjà confirmées');

  if (input.capacity !== undefined) await promoteWaitlist(id); // places libérées par une hausse de capacité → liste d'attente
  return (await Event.findById(id)) ?? updated;
}

export async function publishEvent(actor: Actor, id: string) {
  const event = await getManagedEvent(actor, id);
  if (event.endsAt <= new Date()) throw conflict('EVENT_ENDED', 'Cet événement est déjà terminé');
  const updated = await Event.findOneAndUpdate({ _id: id, status: 'draft' }, { $set: { status: 'published' } }, { returnDocument: 'after' });
  if (!updated) throw conflict('INVALID_STATUS_TRANSITION', 'Seul un brouillon peut être publié');
  return updated;
}

export async function cancelEvent(actor: Actor, id: string) {
  await getManagedEvent(actor, id);
  const updated = await Event.findOneAndUpdate(
    { _id: id, status: { $in: ['draft', 'published'] } },
    { $set: { status: 'cancelled', confirmedCount: 0 } },
    { returnDocument: 'after' },
  );
  if (!updated) throw conflict('INVALID_STATUS_TRANSITION', 'Événement déjà annulé');
  await Ticket.updateMany(
    { event: id, status: { $in: ['confirmed', 'waitlisted'] } },
    { $set: { status: 'cancelled', cancelledAt: new Date(), qrNonce: null, waitlistSeq: null } },
  );
  return updated;
}

export async function addStaff(actor: Actor, id: string, email: string) {
  await getManagedEvent(actor, id);
  const user = await User.findOne({ email, role: 'staff', isActive: true }).select('_id');
  if (!user) throw notFound("Aucun compte « personnel d'entrée » avec cet e-mail", 'STAFF_NOT_FOUND');
  const updated = await Event.findByIdAndUpdate(id, { $addToSet: { staff: user._id } }, { returnDocument: 'after' });
  if (!updated) throw notFound('Événement introuvable');
  return updated;
}

export async function removeStaff(actor: Actor, id: string, userId: string) {
  await getManagedEvent(actor, id);
  const updated = await Event.findByIdAndUpdate(id, { $pull: { staff: userId } }, { returnDocument: 'after' });
  if (!updated) throw notFound('Événement introuvable');
  return updated;
}

/** Tableau de bord de l'organisateur : inscriptions, liste d'attente, présence. */
export async function eventStats(actor: Actor, id: string) {
  const event = await getManagedEvent(actor, id);
  const rows = await Ticket.aggregate<{ _id: string; n: number }>([
    { $match: { event: new Types.ObjectId(id) } },
    { $group: { _id: '$status', n: { $sum: 1 } } },
  ]);
  const count = (s: string) => rows.find((r) => r._id === s)?.n ?? 0;
  const checkedIn = await CheckIn.countDocuments({ event: id });
  const registered = count('confirmed') + count('used');
  return {
    eventId: id,
    capacity: event.capacity,
    registered,
    waitlisted: count('waitlisted'),
    cancelled: count('cancelled'),
    checkedIn,
    attendanceRate: registered === 0 ? 0 : Math.round((checkedIn / registered) * 1000) / 10,
  };
}

