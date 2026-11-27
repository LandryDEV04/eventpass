// Exécuté avant chaque fichier de test, avant l'import de src/config.ts.
process.env['NODE_ENV'] = 'test';
process.env['MONGODB_URI'] ??= 'mongodb://127.0.0.1:27017/unused';
process.env['JWT_ACCESS_SECRET'] = 'test-access-secret-test-access-secret-0001';
process.env['QR_SECRET'] = 'test-qr-secret-test-qr-secret-test-0002';
// Limites très hautes par défaut ; les tests de limitation de débit créent leur propre application.
process.env['GLOBAL_RATE_LIMIT_MAX'] = '100000';
process.env['AUTH_RATE_LIMIT_MAX'] = '100000';
process.env['LOGIN_RATE_LIMIT_MAX'] = '100000';
