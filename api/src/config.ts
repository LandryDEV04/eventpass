import { z } from 'zod';

const placeholder = /^change-me/i;

const schema = z
  .object({
    NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
    PORT: z.coerce.number().int().min(1).max(65535).default(3000),
    MONGODB_URI: z.string().min(1),
    JWT_ACCESS_SECRET: z.string().min(32, 'au moins 32 caractères'),
    QR_SECRET: z.string().min(32, 'au moins 32 caractères'),
    ACCESS_TOKEN_TTL_MINUTES: z.coerce.number().int().min(1).max(60).default(15),
    REFRESH_TOKEN_TTL_DAYS: z.coerce.number().int().min(1).max(90).default(30),
    CORS_ORIGINS: z.string().default(''),
    TRUST_PROXY: z.coerce.number().int().min(0).max(5).default(0),
    GLOBAL_RATE_LIMIT_MAX: z.coerce.number().int().min(1).default(300),
    AUTH_RATE_LIMIT_MAX: z.coerce.number().int().min(1).default(30),
    LOGIN_RATE_LIMIT_MAX: z.coerce.number().int().min(1).default(10),
  })
  .superRefine((env, ctx) => {
    if (env.JWT_ACCESS_SECRET === env.QR_SECRET) {
      ctx.addIssue({ code: 'custom', path: ['QR_SECRET'], message: 'doit être différent de JWT_ACCESS_SECRET' });
    }
    if (env.NODE_ENV === 'production') {
      for (const key of ['JWT_ACCESS_SECRET', 'QR_SECRET'] as const) {
        if (placeholder.test(env[key])) {
          ctx.addIssue({ code: 'custom', path: [key], message: 'valeur d\'exemple interdite en production' });
        }
      }
    }
  });

export type Config = z.infer<typeof schema> & { corsOrigins: string[] };

/** Valide l'environnement au démarrage. N'affiche jamais les valeurs (secrets). */
export function loadConfig(env: NodeJS.ProcessEnv = process.env): Config {
  const parsed = schema.safeParse(env);
  if (!parsed.success) {
    const lines = parsed.error.issues.map((i) => `  - ${i.path.join('.')}: ${i.message}`);
    throw new Error(`Configuration invalide :\n${lines.join('\n')}`);
  }
  const corsOrigins = parsed.data.CORS_ORIGINS.split(',').map((s) => s.trim()).filter(Boolean);
  return { ...parsed.data, corsOrigins };
}

export const config: Config = loadConfig();
