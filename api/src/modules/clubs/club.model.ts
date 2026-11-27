import { Schema, model, type HydratedDocument, type Types } from 'mongoose';
import { applyJson } from '../../lib/mongoose.js';

export interface IClub {
  name: string;
  description: string;
  owner: Types.ObjectId; // organisateur propriétaire du club
  createdAt: Date;
  updatedAt: Date;
}
export type ClubDoc = HydratedDocument<IClub>;

const clubSchema = new Schema<IClub>(
  {
    name: { type: String, required: true, trim: true, maxlength: 80 },
    description: { type: String, default: '', trim: true, maxlength: 1000 },
    owner: { type: Schema.Types.ObjectId, ref: 'User', required: true },
  },
  { timestamps: true },
);
clubSchema.index({ name: 1 }, { unique: true, collation: { locale: 'fr', strength: 2 } }); // nom unique, insensible à la casse
clubSchema.index({ owner: 1 });
clubSchema.index({ name: 'text', description: 'text' });
applyJson(clubSchema);

export const Club = model<IClub>('Club', clubSchema);
