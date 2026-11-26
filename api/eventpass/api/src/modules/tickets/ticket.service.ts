import { conflict, notFound } from '../../lib/errors.js';
import { newNonce, signQr } from '../../lib/qr.js';
import { pageMeta } from '../../lib/schemas.js';
import { Event } from '../events/event.model.js';
import { canManageEvent, getManagedEvent } from '../events/event.service.js';
import type { Role } from '../users/user.model.js';
import { promoteWaitlist, releaseSeat, reserveSeat } from './seats.js';
import type { ListTicketsQuery } from './ticket.schemas.js';
import { Ticket, type TicketDoc, type TicketStatus } from './ticket.model.js';

interface Actor {
  id: string;
  role: Role;
}

/** Billet + code QR signé (le QR n'est donné qu'à son propriétaire, tant que le billet est confirmé). */
export async function ticketWithQr(ticketId: string) {
  const ticket = await Ticket.findById(ticketId).select('+qrNonce').populate('event', 'title location startsAt endsAt status');
  if (!ticket) throw notFound('Billet introuvable');
  const json = ticket.toJSON() as unknown as Record<string, unknown>;
  if (ticket.status === 'confirmed' && ticket.qrNonce) {
    const eventId = String((ticket.populated('event') as { _id: unknown } | undefined)?._id ?? ticket.event);
    json['qr'] = signQr(eventId, String(ticket._id), ticket.qrNonce);
  }
  return json;
}

async function writeTicket(
  eventId: string,
  userId: string,
  existing: TicketDoc | null,
  fields: { status: TicketStatus; qrNonce: string | null; waitlistSeq: number | null },
): Promise<TicketDoc> {
  const already = () => conflict('ALREADY_REGISTERED', 'Vous êtes déjà inscrit à cet événement');
  if (existing) {
    // Ré-inscription après annulation : on réactive le billet (l'index unique event+user reste vrai).
    const t = await Ticket.findOneAndUpdate(
      { _id: existing._id, status: 'cancelled' },
      { $set: { ...fields, cancelledAt: null, usedAt: null } },
      { returnDocument: 'after' },
    );
    if (!t) throw already();
    return t;
  }
  try {
    return await Ticket.create({ event: eventId, user: userId, ...fields });
  } catch (err) {
    if ((err as { code?: number }).code === 11000) throw already();
    throw err;
  }
}

/**
 * Inscription : place confirmée si possible, sinon liste d'attente.
 * Aucune survente : la place est réservée par un incrément atomique conditionnel (voir seats.ts).
 */
export async function registerForEvent(actor: Actor, eventId: string) {
  const event = await Event.findById(eventId);
  if (!event || event.status !== 'published') throw notFound('Événement introuvable');
  if (event.endsAt <= new Date()) throw conflict('EVENT_ENDED', 'Cet événement est terminé');

  const existing = await Ticket.findOne({ event: eventId, user: actor.id });
  if (existing && existing.status !== 'cancelled') throw conflict('ALREADY_REGISTERED', 'Vous êtes déjà inscrit à cet événement');

  let ticket: TicketDoc;
  if (await reserveSeat(eventId)) {
    try {
      ticket = await writeTicket(eventId, actor.id, existing, { status: 'confirmed', qrNonce: newNonce(), waitlistSeq: null });
    } catch (err) {
      await releaseSeat(eventId); // la place réservée n'a servi à personne : on la rend
      throw err;
    }
  } else {
    const bumped = await Event.findByIdAndUpdate(eventId, { $inc: { waitlistSeq: 1 } }, { returnDocument: 'after' }).select('waitlistSeq');
    if (!bumped) throw notFound('Événement introuvable');
    ticket = await writeTicket(eventId, actor.id, existing, { status: 'waitlisted', qrNonce: null, waitlistSeq: bumped.waitlistSeq });
    await promoteWaitlist(eventId); // une place a pu se libérer entre-temps
  }
  return ticketWithQr(String(ticket._id));
}

export async function cancelTicket(actor: Actor, ticketId: string) {
  const ticket = await Ticket.findOne({ _id: ticketId, user: actor.id });
  if (!ticket) throw notFound('Billet introuvable');
  const event = await Event.findById(ticket.event).select('startsAt');
  if (event && event.startsAt <= new Date()) throw conflict('EVENT_STARTED', "L'événement a déjà commencé");

  const previous = await Ticket.findOneAndUpdate(
    { _id: ticketId, user: actor.id, status: { $in: ['confirmed', 'waitlisted'] } },
    { $set: { status: 'cancelled', cancelledAt: new Date(), qrNonce: null, waitlistSeq: null } },
    { returnDocument: 'before' },
  );
  if (!previous) throw conflict('NOT_CANCELLABLE', 'Ce billet ne peut plus être annulé');

  if (previous.status === 'confirmed') {
    await releaseSeat(previous.event);
    await promoteWaitlist(previous.event); // le premier de la liste d'attente prend la place
  }
  return ticketWithQr(ticketId);
}

/** Lecture d'un billet : son propriétaire, l'organisateur de l'événement ou un admin. Sinon 404 (pas de fuite d'existence). */
export async function getTicket(actor: Actor, ticketId: string) {
  const ticket = await Ticket.findById(ticketId).select('user event');
  if (!ticket) throw notFound('Billet introuvable');
  const isOwner = String(ticket.user) === actor.id;
  if (!isOwner) {
    const event = await Event.findById(ticket.event).select('organizer');
    if (!event || !canManageEvent(actor, event)) throw notFound('Billet introuvable');
  }
  const json = await ticketWithQr(ticketId);
  if (!isOwner) delete json['qr'];
  return json;
}

export async function listMyTickets(actor: Actor, { page, limit, status }: ListTicketsQuery) {
  const filter = { user: actor.id, ...(status && { status }) };
  const [data, total] = await Promise.all([
    Ticket.find(filter).sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit).populate('event', 'title location startsAt endsAt status'),
    Ticket.countDocuments(filter),
  ]);
  return { data, meta: pageMeta(page, limit, total) };
}

export async function listEventTickets(actor: Actor, eventId: string, { page, limit, status }: ListTicketsQuery) {
  await getManagedEvent(actor, eventId);
  const filter = { event: eventId, ...(status && { status }) };
  const sort: Record<string, 1> = status === 'waitlisted' ? { waitlistSeq: 1 } : { createdAt: 1 };
  const [data, total] = await Promise.all([
    Ticket.find(filter).sort(sort).skip((page - 1) * limit).limit(limit).populate('user', 'name email'),
    Ticket.countDocuments(filter),
  ]);
  return { data, meta: pageMeta(page, limit, total) };
}
