import type { Types } from 'mongoose';
import { newNonce } from '../../lib/qr.js';
import { Event } from '../events/event.model.js';
import { Ticket } from './ticket.model.js';

type Id = string | Types.ObjectId;

/**
 * Réserve une place de façon ATOMIQUE : le compteur n'est incrémenté que s'il reste de la place.
 * Un seul findOneAndUpdate conditionnel → impossible de survendre, même avec 1000 requêtes simultanées.
 */
export async function reserveSeat(eventId: Id): Promise<boolean> {
  const updated = await Event.findOneAndUpdate(
    {
      _id: eventId,
      status: 'published',
      $or: [{ capacity: null }, { $expr: { $lt: ['$confirmedCount', '$capacity'] } }],
    },
    { $inc: { confirmedCount: 1 } },
    { returnDocument: 'after' },
  ).select('_id');
  return updated !== null;
}

export async function releaseSeat(eventId: Id): Promise<void> {
  await Event.updateOne({ _id: eventId, confirmedCount: { $gt: 0 } }, { $inc: { confirmedCount: -1 } });
}

/**
 * Promeut la liste d'attente DANS L'ORDRE (waitlistSeq croissant) tant qu'il reste des places.
 * Idempotent et sûr en concurrence : réserver une place puis "réclamer" atomiquement le premier billet en attente.
 */
export async function promoteWaitlist(eventId: Id): Promise<number> {
  let promoted = 0;
  for (let i = 0; i < 1000; i++) {
    if (!(await reserveSeat(eventId))) break;
    const ticket = await Ticket.findOneAndUpdate(
      { event: eventId, status: 'waitlisted' },
      { $set: { status: 'confirmed', qrNonce: newNonce(), waitlistSeq: null } },
      { sort: { waitlistSeq: 1 }, returnDocument: 'after' },
    );
    if (!ticket) {
      await releaseSeat(eventId); // personne en attente : on rend la place
      break;
    }
    promoted++; // point d'extension : notifier l'utilisateur promu (push FCM)
  }
  return promoted;
}
