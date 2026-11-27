import argon2 from 'argon2';

// Paramètres Argon2id recommandés par l'OWASP (19 MiB, 2 itérations, 1 thread).
const options = { type: argon2.argon2id, memoryCost: 19_456, timeCost: 2, parallelism: 1 } as const;

export const hashPassword = (plain: string): Promise<string> => argon2.hash(plain, options);

export const verifyPassword = async (hash: string, plain: string): Promise<boolean> => {
  try {
    return await argon2.verify(hash, plain);
  } catch {
    return false;
  }
};

let dummyHash: Promise<string> | undefined;
/** Hash factice : vérifié quand l'e-mail n'existe pas, pour égaliser le temps de réponse du login. */
export const getDummyHash = (): Promise<string> => (dummyHash ??= hashPassword('dummy-password-for-timing-equalisation'));
