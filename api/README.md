# EventPass — API (sujet T8)

API REST sécurisée pour la billetterie des événements du campus : les clubs publient des événements, les participants s'inscrivent (places limitées ou illimitées, liste d'attente), reçoivent un billet avec **QR signé**, et le personnel d'entrée le valide (en ligne ou **hors ligne avec synchronisation**).

> Équipe & rôles : _à compléter_ — Responsable API : _Fawzia_ · Application mobile : Flutter + BLoC (dossier `app/`)

**Stack** : Node.js ≥ 24 · Express 5 · TypeScript · Mongoose 9 · MongoDB · Zod · Argon2id · JWT · Vitest + Supertest.

## Lancer en local (< 10 minutes)

```bash
cd api
cp .env.example .env            # puis remplacer les 2 secrets (commande dans le fichier)
npm install
docker run -d -p 27017:27017 mongo:8     # ou MongoDB Atlas : coller l'URI dans MONGODB_URI
npm run seed -- --reset         # comptes de test + données de démonstration
npm run dev                     # http://localhost:3000/health
npm test                        # 58 tests (MONGODB_URI_TEST=mongodb://127.0.0.1:27017 pour utiliser votre mongod,
                                #           sinon mongodb-memory-server télécharge un binaire au 1er lancement)
```

Exemples de requêtes prêtes à l'emploi : [`requests.http`](requests.http).

## Comptes de test (après `npm run seed`) — mot de passe : `EventPass#2026`

| Rôle | E-mail |
|---|---|
| admin | admin@eventpass.test |
| organizer (Club Informatique BIT) | organisateur1@eventpass.test |
| organizer (Club Arts & Culture) | organisateur2@eventpass.test |
| staff (affecté aux 3 événements publiés) | staff1@eventpass.test |
| participant | alice@ · bob@ · chloe@ · david@ · esther@eventpass.test |

« Nuit de l'informatique » (3 places) a 3 inscrits confirmés et 2 en liste d'attente : parfait pour la démo.

## Endpoints (`/api/v1`) — toutes les routes, sauf `/auth/*` et `/health`, exigent `Authorization: Bearer <accessToken>`

| Méthode | Chemin | Rôle | Succès | Principales erreurs |
|---|---|---|---|---|
| POST | `/auth/register` | public | 201 | 409 `EMAIL_TAKEN`, 422, 429 |
| POST | `/auth/login` | public | 200 | 401 `INVALID_CREDENTIALS`, 422, 429 |
| POST | `/auth/refresh` | public | 200 | 401 `REFRESH_INVALID` (réutilisation ⇒ famille révoquée) |
| POST | `/auth/logout` | public | 204 | 422 |
| POST | `/auth/logout-all` | connecté | 204 | 401 |
| GET | `/auth/me` | connecté | 200 | 401 |
| GET | `/clubs?q=&page=&limit=` | connecté | 200 | 422 |
| POST | `/clubs` | organizer, admin | 201 | 403, 409 `CLUB_NAME_TAKEN`, 422 |
| GET | `/clubs/:id` | connecté | 200 | 404 |
| PATCH | `/clubs/:id` | propriétaire, admin | 200 | 403, 404, 409 |
| GET | `/events?scope=&q=&clubId=&from=&to=&includePast=&status=&page=&limit=` | connecté (`managed`: organizer/admin ; `assigned`: staff/admin) | 200 | 403, 422 |
| POST | `/events` | propriétaire du club, admin | 201 (brouillon) | 403, 404, 422 |
| GET | `/events/:id` | connecté (brouillon : gestionnaires seulement) | 200 | 404 |
| PATCH | `/events/:id` | organisateur de l'événement, admin | 200 | 403, 409 `CAPACITY_BELOW_CONFIRMED` / `EVENT_CANCELLED`, 422 |
| POST | `/events/:id/publish` · `/cancel` | organisateur de l'événement, admin | 200 | 403, 409 `INVALID_STATUS_TRANSITION` |
| GET | `/events/:id/stats` | organisateur de l'événement, admin | 200 | 403 |
| POST · DELETE | `/events/:id/staff` · `/events/:id/staff/:userId` | organisateur de l'événement, admin | 200 | 403, 404 `STAFF_NOT_FOUND` |
| POST | `/events/:id/tickets` (s'inscrire) | connecté | 201 `confirmed` ou `waitlisted` | 404, 409 `ALREADY_REGISTERED` / `EVENT_ENDED` |
| GET | `/events/:id/tickets?status=` | organisateur de l'événement, admin | 200 | 403 |
| GET | `/tickets/me?status=` | connecté | 200 | 422 |
| GET | `/tickets/:id` | propriétaire (avec `qr`) · organisateur/admin (sans `qr`) | 200 | 404 |
| POST | `/tickets/:id/cancel` | propriétaire | 200 | 404, 409 `NOT_CANCELLABLE` / `EVENT_STARTED` |
| POST | `/checkins` (scan en ligne) | staff affecté, organisateur, admin | 200 | 403, 409 `TICKET_ALREADY_USED` / `TICKET_NOT_VALID` / `QR_SUPERSEDED`, 422 `QR_INVALID` |
| POST | `/events/:id/checkins/sync` (lot hors ligne, ≤ 100) | staff affecté, organisateur, admin | 200 (statut par scan) | 403, 422 |
| GET | `/events/:id/checkins` | staff affecté, organisateur, admin | 200 | 403 |
| GET · PATCH | `/admin/users` · `/admin/users/:id` | admin | 200 | 403, 409 `SELF_UPDATE` |

**Format d'erreur unique** : `{ "error": { "code": "…", "message": "…", "details": [...], "requestId": "…" } }`.
**Listes** : `{ "data": [...], "meta": { "page", "limit", "total", "totalPages" } }`, `limit` ≤ 50.

## Règles du sujet T8 appliquées côté serveur

| Règle | Mécanisme |
|---|---|
| Billet validé une seule fois | passage `confirmed → used` par **un seul** `findOneAndUpdate` conditionnel + index unique `checkIns.ticket` |
| QR signés, vérifiés par le serveur | `EP1.<event>.<ticket>.<nonce>.<HMAC-SHA256>` ; signature vérifiée **avant** tout accès base ; nonce renouvelé à chaque émission (ancien QR ⇒ `QR_SUPERSEDED`) |
| Places jamais survendues | `$inc` atomique sur `events.confirmedCount` **seulement si** `confirmedCount < capacity` (testé : 12 requêtes simultanées / 3 places) |
| Liste d'attente promue dans l'ordre | rang `waitlistSeq` (compteur atomique) ; promotion = réserver une place puis réclamer atomiquement le plus petit rang |
| Fonctionnalité avancée : validation hors ligne | `/checkins/sync` : lot idempotent (`clientOpId`), résultat par scan (`accepted` / `already_synced` / `rejected`) |

## Sécurité : exigences du cahier → implémentation

| Exigence | Où / comment |
|---|---|
| A1–A2 Node/Express 5/TS, couches | `src/modules/<ressource>/{routes,controller,service,model,schemas}` |
| A3 config validée, aucun secret dans Git | `src/config.ts` (Zod, échec au démarrage, valeurs jamais affichées, secrets d'exemple interdits en production) ; `.env` ignoré |
| A4 validation de tout, champs inconnus supprimés | Zod sur body/query/params (`middlewares/validate.ts`) ; ObjectId strict ⇒ pas d'injection NoSQL |
| A5 format d'erreur unique | `middlewares/error.ts` ; jamais de stack trace au client |
| A6 mots de passe, jetons, déconnexion | Argon2id (19 MiB, t=2) · JWT HS256 15 min (iss/aud vérifiés, `alg` figé) · refresh opaque 256 bits **stocké haché (SHA-256)**, **rotation** + détection de réutilisation · `logout` / `logout-all` |
| A7 autorisation par objet + rôles | `canManageEvent` / `canScanEvent` ; 4 rôles ; un billet n'est lisible que par son propriétaire ou l'organisateur (404 sinon) |
| A8 ≥ 3 ressources liées | `clubs → events → tickets → checkIns` (+ `users`, `sessions`) |
| A9 pagination, filtres | `page/limit ≤ 50` partout ; recherche texte, club, dates, statut |
| A10 index | texte (clubs, events), `(event,user)` unique, `(event,status,waitlistSeq)`, `(status,startsAt)`, `checkIns.ticket` unique, TTL sur `sessions` |
| A11 helmet, débit, taille | helmet ; limiteurs global / auth (par IP) / login (par e-mail) ; corps ≤ 32 Ko |
| A12 tests | 58 tests d'intégration : auth, chaque ressource, **un test d'autorisation par ressource** |
| A13 documentation | ce tableau + `requests.http` |
| A14 déploiement HTTPS | `Dockerfile` ; voir ci-dessous |

Correspondance OWASP API Top 10 (2023) pour le rapport : API1 BOLA → contrôles par objet + tests ; API2 authentification → Argon2id, rotation, limitation de débit ; API3 propriétés des objets → vues `eventView` (compteurs cachés aux participants), Zod anti mass-assignment ; API4 ressources → pagination plafonnée, limites de débit, taille du corps ; API5 fonctions → `requireRole` + règles métier ; API6 flux métier sensibles → inscriptions et scans atomiques ; API8 mauvaise configuration → helmet, CORS fermé, config validée ; API9 inventaire → un seul `/api/v1`, `/health` ; API10 consommation d'API tierces → aucune.

## Déploiement (A14)

1. **MongoDB Atlas** : cluster gratuit, utilisateur dédié, liste d'accès IP, copier l'URI.
2. **Render / Railway / Fly** (HTTPS fourni) : déployer le dossier `api/` avec le `Dockerfile`. Variables : `NODE_ENV=production`, `MONGODB_URI`, `JWT_ACCESS_SECRET`, `QR_SECRET` (aléatoires, différents), `TRUST_PROXY=1`.
3. Données de démo : `ALLOW_SEED=true npm run seed` une fois (depuis votre machine avec l'URI Atlas), puis retirer.
4. Mettre l'URL HTTPS dans l'application (`--dart-define=API_URL=…`).

## Contrat pour l'application Flutter

- Corps de réponse : `{ user, accessToken, refreshToken, tokenType, expiresIn }` à l'inscription / connexion.
- **Refresh à usage unique** : l'app doit faire un *single-flight* (une seule requête de refresh à la fois, les autres attendent) et remplacer le jeton stocké ; rejouer un ancien jeton déconnecte la session.
- Erreurs 422 : `error.details[] = { location, path, message }` → afficher à côté des champs.
- QR : afficher `ticket.qr` tel quel (ex. `qr_flutter`). Hors ligne : l'app **enregistre** chaque scan avec un `clientOpId` unique (outbox) et l'envoie à `/checkins/sync` ; le serveur reste l'arbitre.

## Limitations connues

- Un scan hors ligne ne peut pas être vérifié sur l'appareil (HMAC = secret côté serveur) : le contrôle réel a lieu à la synchronisation. Amélioration possible : signature asymétrique (Ed25519) pour vérifier hors ligne avec la clé publique.
- L'inscription permet de choisir `organizer` (rôle sans privilège sur les données des autres) ; en production on ajouterait une validation par un admin.
- Pas de transactions MongoDB : la cohérence repose sur des opérations atomiques à document unique et des compensations (documentées dans `tickets/seats.ts`).
- Pas de notification push à la promotion de liste d'attente (point d'extension marqué dans `promoteWaitlist`).
- Pas de verrouillage de compte après N échecs (limiteur par e-mail à la place) ; pas de vérification d'e-mail ni de réinitialisation de mot de passe.
- Pas de paiement : événements gratuits, avec ou sans limite de places.
