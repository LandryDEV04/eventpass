import { Schema, model, type Types } from 'mongoose';
import { applyJson } from '../../lib/mongoose.js';

export interface ICheckIn {
  event: Types.ObjectId;
  ticket: Types.ObjectId;
  staff: Types.ObjectId;
  mode: 'online' | 'offline';
  scannedAt: Date; // heure du scan sur l'appareil (peut précéder la synchronisation)
  clientOpId: string | null; // identifiant d'opération généré par l'appli : rend la synchronisation idempotente
  createdAt: Date;
}

const checkInSchema = new Schema<ICheckIn>(
  {
    event: { type: Schema.Types.ObjectId, ref: 'Event', required: true },
    ticket: { type: Schema.Types.ObjectId, ref: 'Ticket', required: true },
    staff: { type: Schema.Types.ObjectId, ref: 'User', required: true },
    mode: { type: String, enum: ['online', 'offline'], required: true },
    scannedAt: { type: Date, required: true },
    clientOpId: { type: String, default: null, maxlength: 64 },
  },
  { timestamps: { createdAt: true, updatedAt: false } },
);
checkInSchema.index({ ticket: 1 }, { unique: true }); // un billet = une seule validation, garanti par la base
checkInSchema.index({ event: 1, scannedAt: -1 });
checkInSchema.index(
  { staff: 1, clientOpId: 1 },
  { unique: true, partialFilterExpression: { clientOpId: { $type: 'string' } } },
);
applyJson(checkInSchema);

export const CheckIn = model<ICheckIn>('CheckIn', checkInSchema);
