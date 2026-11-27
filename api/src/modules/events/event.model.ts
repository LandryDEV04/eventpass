import { Schema, model, type HydratedDocument, type Types } from 'mongoose';
import { applyJson } from '../../lib/mongoose.js';

export const EVENT_STATUSES = ['draft', 'published', 'cancelled'] as const;
export type EventStatus = (typeof EVENT_STATUSES)[number];

export interface IEvent {
  club: Types.ObjectId;
  organizer: Types.ObjectId; // propriétaire du club au moment de la création (évite une jointure à chaque contrôle d'accès)
  title: string;
  description: string;
  location: string;
  startsAt: Date;
  endsAt: Date;
  capacity: number | null; // null = places illimitées (événement gratuit sans limite)
  confirmedCount: number; // places occupées : modifié UNIQUEMENT par des $inc atomiques conditionnels
  waitlistSeq: number; // compteur croissant : donne son rang d'arrivée à la liste d'attente
  status: EventStatus;
  staff: Types.ObjectId[]; // personnel d'entrée affecté
  createdAt: Date;
  updatedAt: Date;
}
export type EventDoc = HydratedDocument<IEvent>;

const eventSchema = new Schema<IEvent>(
  {
    club: { type: Schema.Types.ObjectId, ref: 'Club', required: true },
    organizer: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    title: { type: String, required: true, trim: true, maxlength: 120 },
    description: { type: String, default: '', trim: true, maxlength: 2000 },
    location: { type: String, required: true, trim: true, maxlength: 200 },
    startsAt: { type: Date, required: true },
    endsAt: { type: Date, required: true },
    capacity: { type: Number, default: null, min: 1 },
    confirmedCount: { type: Number, default: 0, min: 0 },
    waitlistSeq: { type: Number, default: 0, min: 0 },
    status: { type: String, enum: EVENT_STATUSES, default: 'draft', required: true },
    staff: { type: [{ type: Schema.Types.ObjectId, ref: 'User' }], default: [] },
  },
  { timestamps: true },
);
// Index des requêtes de liste / filtre / tri
eventSchema.index({ status: 1, startsAt: 1 });
eventSchema.index({ club: 1, startsAt: -1 });
eventSchema.index({ organizer: 1, startsAt: -1 });
eventSchema.index({ staff: 1, startsAt: 1 });
eventSchema.index({ title: 'text', description: 'text', location: 'text' });
applyJson(eventSchema);

export const Event = model<IEvent>('Event', eventSchema);
