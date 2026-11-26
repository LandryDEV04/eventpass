import { Schema, model, type HydratedDocument } from 'mongoose';
import { applyJson } from '../../lib/mongoose.js';

export const ROLES = ['participant', 'organizer', 'staff', 'admin'] as const;
export type Role = (typeof ROLES)[number];

export interface IUser {
  email: string;
  name: string;
  passwordHash: string;
  role: Role;
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}
export type UserDoc = HydratedDocument<IUser>;

const userSchema = new Schema<IUser>(
  {
    email: { type: String, required: true, unique: true, lowercase: true, trim: true, maxlength: 254 },
    name: { type: String, required: true, trim: true, maxlength: 100 },
    passwordHash: { type: String, required: true, select: false },
    role: { type: String, enum: ROLES, default: 'participant', required: true },
    isActive: { type: Boolean, default: true },
  },
  { timestamps: true },
);
userSchema.index({ role: 1, createdAt: -1 });
applyJson(userSchema, ['passwordHash']);

export const User = model<IUser>('User', userSchema);
