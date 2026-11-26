import { z } from 'zod';

const email = z.string().trim().toLowerCase().email().max(254);
// Longueur plafonnée : évite qu'un mot de passe géant serve à saturer le CPU d'Argon2.
const password = z.string().min(10, 'au moins 10 caractères').max(128);

export const registerBody = z.object({
  email,
  password: password.refine((p) => /[a-zA-Z]/.test(p) && /\d/.test(p), 'doit contenir une lettre et un chiffre'),
  name: z.string().trim().min(2).max(100),
  // Seuls les rôles sans privilège peuvent être choisis à l'inscription ; staff et admin sont attribués par un administrateur.
  role: z.enum(['participant', 'organizer']).default('participant'),
});
export type RegisterInput = z.infer<typeof registerBody>;

export const loginBody = z.object({ email, password: z.string().min(1).max(128) });
export type LoginInput = z.infer<typeof loginBody>;

export const refreshBody = z.object({ refreshToken: z.string().min(20).max(200) });
export type RefreshInput = z.infer<typeof refreshBody>;
