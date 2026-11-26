import { Schema, model, type Types } from 'mongoose';

/** Une session = un jeton de rafraîchissement. Les rotations successives partagent un même familyId. */
export interface ISession {
  user: Types.ObjectId;
  familyId: string;
  tokenHash: string; // SHA-256 du jeton : le jeton lui-même n'est jamais stocké
  expiresAt: Date;
  revokedAt: Date | null;
  createdAt: Date;
}

const sessionSchema = new Schema<ISession>(
  {
    user: { type: Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    familyId: { type: String, required: true, index: true },
    tokenHash: { type: String, required: true, unique: true },
    expiresAt: { type: Date, required: true },
    revokedAt: { type: Date, default: null },
  },
  { timestamps: { createdAt: true, updatedAt: false } },
);
sessionSchema.index({ expiresAt: 1 }, { expireAfterSeconds: 0 }); // purge automatique des sessions expirées

export const Session = model<ISession>('Session', sessionSchema);
