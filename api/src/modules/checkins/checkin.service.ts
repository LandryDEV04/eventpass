import { AppError, conflict, forbidden, notFound, unprocessable } from '../../lib/errors.js';
import { verifyQr } from '../../lib/qr.js';
import { pageMeta } from '../../lib/schemas.js';
import { Event } from '../events/event.model.js';
import { canScanEvent } from '../events/event.service.js';
import { Ticket } from '../tickets/ticket.model.js';
import { User, type Role } from '../users/user.model.js';
import { CheckIn } from './checkin.model.js';
import type { SyncInput } from './checkin.schemas.js';

interface Actor {
  id: string;
  role: Role;
}

interface ScanOptions {
  mode: 'online' | 'offline';
  scannedAt?: Date;
  clientOpId?: string;
  expectedEventId?: string;
}

const CLOCK_SKEW_MS = 5 * 60 * 1000;

async function result(checkIn: InstanceType<typeof CheckIn>, replayed: boolean) {
  const ticket = await Ticket.findById(checkIn.ticket).select('user');
  const holder = ticket ? await User.findById(ticket.user).select('name') : null;
  return { checkIn, holder: holder ? { id: String(holder._id), name: holder.name } : null, replayed };
}

/**
 * Valide un billet à l'entrée.
 *  1. La signature du QR est vérifiée sans toucher la base ;
 *  2. le scanneur doit être affecté à l'événement (ou organisateur / admin) ;
 *  3. le passage confirmed → used est UN SEUL findOneAndUpdate conditionnel : de deux scans simultanés, un seul gagne ;
 *  4. l'index unique sur checkIns.ticket est un second verrou.
 */
export async function scanTicket(actor: Actor, payload: string, opts: ScanOptions) {
  const qr = verifyQr(payload);
  if (opts.expectedEventId && opts.expectedEventId !== qr.eventId) {
    throw conflict('EVENT_MISMATCH', "Ce billet est valable pour un autre événement");
  }

  const event = await Event.findById(qr.eventId);
  if (!event) throw notFound('Billet introuvable', 'TICKET_NOT_FOUND');
  if (!canScanEvent(actor, event)) throw forbidden("Vous n'êtes pas affecté à l'entrée de cet événement");
  if (event.status !== 'published') throw conflict('EVENT_NOT_ACTIVE', "L'événement n'est pas actif");

  if (opts.clientOpId) {
    const replay = await CheckIn.findOne({ staff: actor.id, clientOpId: opts.clientOpId });
    if (replay) return result(replay, true); // synchronisation rejouée : même réponse, aucun effet de bord
  }

  const now = new Date();
  if (opts.scannedAt && opts.scannedAt.getTime() > now.getTime() + CLOCK_SKEW_MS) {
    throw unprocessable('INVALID_TIMESTAMP', "L'heure du scan est dans le futur");
  }
  const scannedAt = opts.scannedAt ?? now;

  const ticket = await Ticket.findOneAndUpdate(
    { _id: qr.ticketId, event: qr.eventId, status: 'confirmed', qrNonce: qr.nonce },
    { $set: { status: 'used', usedAt: scannedAt } },
    { returnDocument: 'after' },
  );

  if (!ticket) {
    const current = await Ticket.findById(qr.ticketId).select('+qrNonce status usedAt event');
    if (!current || String(current.event) !== qr.eventId) throw notFound('Billet introuvable', 'TICKET_NOT_FOUND');
    if (current.status === 'used') throw conflict('TICKET_ALREADY_USED', 'Billet déjà validé', { usedAt: current.usedAt });
    if (current.status !== 'confirmed') throw conflict('TICKET_NOT_VALID', "Ce billet n'est pas valide (annulé ou en liste d'attente)");
    throw conflict('QR_SUPERSEDED', 'Ce code QR a été remplacé par un plus récent');
  }

  try {
    const checkIn = await CheckIn.create({
      event: qr.eventId,
      ticket: ticket._id,
      staff: actor.id,
      mode: opts.mode,
      scannedAt,
      clientOpId: opts.clientOpId ?? null,
    });
    return await result(checkIn, false);
  } catch (err) {
    await Ticket.updateOne({ _id: ticket._id, status: 'used' }, { $set: { status: 'confirmed', usedAt: null } }); // on annule la validation
    if ((err as { code?: number }).code === 11000) throw conflict('TICKET_ALREADY_USED', 'Billet déjà validé');
    throw err;
  }
}

/** Synchronisation d'une file de scans faits hors ligne (outbox). Idempotente grâce à clientOpId. */
export async function syncScans(actor: Actor, eventId: string, { scans }: SyncInput) {
  const event = await Event.findById(eventId);
  if (!event || !canScanEvent(actor, event)) throw forbidden("Vous n'êtes pas affecté à l'entrée de cet événement");

  const results: { clientOpId: string; status: 'accepted' | 'already_synced' | 'rejected'; code?: string; message?: string }[] = [];
  for (const scan of scans) {
    try {
      const r = await scanTicket(actor, scan.payload, {
        mode: 'offline',
        scannedAt: scan.scannedAt,
        clientOpId: scan.clientOpId,
        expectedEventId: eventId,
      });
      results.push({ clientOpId: scan.clientOpId, status: r.replayed ? 'already_synced' : 'accepted' });
    } catch (err) {
      if (!(err instanceof AppError)) throw err;
      results.push({ clientOpId: scan.clientOpId, status: 'rejected', code: err.code, message: err.message });
    }
  }
  return { results };
}

export async function listCheckIns(actor: Actor, eventId: string, page: number, limit: number) {
  const event = await Event.findById(eventId);
  if (!event) throw notFound('Événement introuvable');
  if (!canScanEvent(actor, event)) throw forbidden("Vous n'êtes pas affecté à cet événement");
  const filter = { event: eventId };
  const [data, total] = await Promise.all([
    CheckIn.find(filter).sort({ scannedAt: -1 }).skip((page - 1) * limit).limit(limit),
    CheckIn.countDocuments(filter),
  ]);
  return { data, meta: pageMeta(page, limit, total) };
}
