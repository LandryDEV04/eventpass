import { Schema, model, type HydratedDocument, type Types } from 'mongoose';
import { applyJson } from '../../lib/mongoose.js';

export const TICKET_STATUSES = ['confirmed', 'waitlisted', 'cancelled', 'used'] as const;
export type TicketStatus = (typeof TICKET_STATUSES)[number];

export interface ITicket {
  event: Types.ObjectId;
  user: Types.ObjectId;
  status: TicketStatus;
  waitlistSeq: number | null; // rang dans la liste d'attente (plus petit = servi en premier)
  qrNonce: string | null; // nonce du QR courant ; null tant que le billet n'est pas confirmé
  usedAt: Date | null;
  cancelledAt: Date | null;
  createdAt: Date;
  updatedAt: Date;
}
export type TicketDoc = HydratedDocument<ITicket>;

const ticketSchema = new Schema<ITicket>(
  {
    event: { type: Schema.Types.ObjectId, ref: 'Event', required: true },
    user: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    status: { type: String, enum: TICKET_STATUSES, required: true },
    waitlistSeq: { type: Number, default: null },
    qrNonce: { type: String, default: null, select: false },
    usedAt: { type: Date, default: null },
    cancelledAt: { type: Date, default: null },
  },
  { timestamps: true },
);
ticketSchema.index({ event: 1, user: 1 }, { unique: true }); // un seul billet par personne et par événement
ticketSchema.index({ event: 1, status: 1, waitlistSeq: 1 }); // promotion de la liste d'attente dans l'ordre
ticketSchema.index({ user: 1, createdAt: -1 }); // "mes billets"
applyJson(ticketSchema, ['qrNonce']);

export const Ticket = model<ITicket>('Ticket', ticketSchema);
