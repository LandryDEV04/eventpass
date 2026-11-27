import type { Schema } from 'mongoose';

/** Sérialisation JSON uniforme : _id → id, pas de __v, jamais de champs sensibles. */
export function applyJson(schema: Schema, hidden: string[] = []): void {
  schema.set('toJSON', {
    transform(_doc, ret: Record<string, unknown>) {
      ret['id'] = String(ret['_id']);
      delete ret['_id'];
      delete ret['__v'];
      for (const key of hidden) delete ret[key];
      return ret;
    },
  });
}
