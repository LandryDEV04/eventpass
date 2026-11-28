# EventPass

Application mobile de billetterie et de gestion d'événements sur le campus universitaire.

EventPass permet aux clubs d'organiser des événements, aux participants de s'inscrire et d'obtenir un billet avec code QR, et au personnel à l'entrée de valider les billets par scan. Le serveur garantit qu'un billet n'est utilisé qu'une seule fois, que les places ne sont jamais survendues et que la liste d'attente est respectée.

> Projet T8 du cours *Développement mobile avancé* (BIT, 3e année) – Dr Lebian Wilfried NIKIEMA.
> 
## Équipe

| Membre | Rôle |
|--------|------|
| OUEDRAOGO Landry | Gestion du dépôt, relecture des PR, coordination,Matricule:bs0074 |
| OUATTARA Fawzia | Responsable API Matricule:bs00722 |
|  BIRBA Casimir | Responsable application mobile Matricule:bs00661 |
|  Sandrine | Responsable produit / UX Matricule:bs00741|
| BONKOUNGOU Mariatou | Responsable qualité (plan de tests, CI, livrables) Matricule:bs00663 |

## Liens--"

| Ressource | Lien |
|-----------|------|
| API déployée | http://localhost:3000|
| APK de release (v1.0.0) | https://drive.google.com/file/d/1WfnDcAcYDvWcZsJiUDO3svzN78Atu20P/view?usp=drive_link |
| Vidéo de démonstration (3 min max) | [lien à compléter] |
| Tableau de tâches | https://github.com/users/LandryDEV04/projects/2 |

## Fonctionnalités

**Participant**
- Parcourir et filtrer les événements (club, date, gratuit ou payant)
- S'inscrire à un événement gratuit ou à places limitées
- Recevoir un billet avec code QR
- Être placé en liste d'attente quand l'événement est complet

**Personnel à l'entrée**
- Scanner un billet pour le valider
- Validation hors ligne avec synchronisation ultérieure (outbox)

**Organisateur**
- Créer et gérer les événements de son club
- Tableau de bord : inscriptions et présence

## Règles appliquées côté serveur

- Un billet ne peut être validé qu'une seule fois.
- Les codes QR sont signés et vérifiés par le serveur.
- Les places ne sont jamais survendues, même avec des inscriptions simultanées.
- La liste d'attente est promue dans l'ordre d'arrivée.
- Chaque utilisateur n'accède qu'aux données autorisées pour son rôle (participant, organisateur, personnel).

## Stack technique

| Partie | Technologies |
|--------|--------------|
| Application mobile | Flutter, BLoC / Cubit, Clean Architecture (par fonctionnalité) |
| API | Node.js, Express, TypeScript, MongoDB, Mongoose |
| Qualité | Jest, Supertest, `flutter_test`, `bloc_test`, GitHub Actions |

## Structure du dépôt

```
eventpass/
├── api/                  API Node.js (src/, test/, package.json, .env.example)
├── app/                  Application Flutter (lib/, test/, pubspec.yaml)
├── docs/                 design.pdf, report.pdf, slides.pdf, plan-tests-qa.md, screenshots/
├── .github/workflows/    Pipeline CI
└── README.md
```

## Lancer le projet en local

### Prérequis

- Node.js 24 ou plus récent
- Flutter (version stable actuelle)
- Une base MongoDB (locale ou MongoDB Atlas)

### 1. API

```bash
cd api
cp .env.example .env      # puis renseigner les variables (voir ci-dessous)
npm install
npm run seed              # données de démonstration et comptes de test
npm run dev               # l'API démarre sur http://localhost:3000
```

Variables d'environnement (`api/.env`) :

| Variable | Description |
|----------|-------------|
| `PORT` | Port de l'API |
| `MONGODB_URI` | Chaîne de connexion MongoDB |
| `JWT_ACCESS_SECRET` | Secret du jeton d'accès |
| `JWT_REFRESH_SECRET` | Secret du jeton de rafraîchissement |
| `QR_SIGNING_SECRET` | Clé de signature des codes QR |

> Ne jamais commiter le fichier `.env`. Seul `.env.example` (sans valeurs réelles) est versionné.

### 2. Application mobile

```bash
cd app
flutter pub get
flutter run --dart-define=API_URL=http://10.0.2.2:3000
```

Sur un émulateur Android, `10.0.2.2` désigne la machine hôte. Sur un vrai téléphone, utiliser l'adresse IP de l'ordinateur ou l'URL de l'API déployée.

### 3. Tests

```bash
cd api && npm test
cd app && flutter test
```

## Comptes de test

Créés par `npm run seed`.

| Rôle | E-mail | Mot de passe |
|------|--------|--------------|
| Organisateur | [à compléter] | [à compléter] |
| Participant | [à compléter] | [à compléter] |
| Personnel à l'entrée | [à compléter] | [à compléter] |

## Endpoints de l'API

> Tableau à ajuster avec les routes réellement implémentées.

| Méthode | Chemin | Rôle | Succès | Description |
|---------|--------|------|--------|-------------|
| POST | `/auth/register` | Public | 201 | Inscription |
| POST | `/auth/login` | Public | 200 | Connexion |
| POST | `/auth/refresh` | Public | 200 | Renouveler le jeton d'accès |
| POST | `/auth/logout` | Authentifié | 204 | Déconnexion (révoque la session) |
| GET | `/clubs` | Authentifié | 200 | Liste des clubs |
| GET | `/events` | Authentifié | 200 | Liste paginée et filtrable des événements |
| POST | `/events` | Organisateur | 201 | Créer un événement |
| PATCH | `/events/:id` | Organisateur du club | 200 | Modifier un événement |
| POST | `/events/:id/tickets` | Participant | 201 | S'inscrire et obtenir un billet (ou liste d'attente) |
| DELETE | `/tickets/:id` | Propriétaire du billet | 204 | Annuler une inscription |
| GET | `/tickets/me` | Participant | 200 | Mes billets |
| POST | `/checkins` | Personnel | 201 | Valider un billet par scan du QR |
| GET | `/events/:id/dashboard` | Organisateur du club | 200 | Inscriptions et présence |

Les erreurs suivent un format unique pour toute l'API (codes `400`, `401`, `403`, `404`, `409`, `422`).

## Tests et intégration continue

Le plan de tests complet est dans [`docs/plan-tests-qa.md`](docs/plan-tests-qa.md).

À chaque Pull Request et à chaque push sur `main`, la CI :
1. installe les dépendances (API et Flutter) ;
2. exécute le lint (`ESLint`, `flutter analyze`) ;
3. lance les tests de l'API (unitaires et intégration) ;
4. lance les tests Flutter ;
5. vérifie le build.

Le merge est bloqué si une étape échoue.

## Organisation du travail

- Une branche dédiée par modification, puis une Pull Request relue par un autre membre avant fusion.
- Aucun push direct sur `main`.
- Commits réguliers et explicites pour identifier la contribution de chacun.
- Suivi des bugs via les issues GitHub, avec les labels `bloquant`, `majeur`, `mineur`.

## Limitations connues

- [à compléter, par exemple : paiement non géré, notifications push absentes, etc.]

## Documentation

- [Plan de tests et démarche qualité](docs/plan-tests-qa.md)
- [Document de conception](docs/design.pdf)
- [Rapport final](docs/report.pdf)
- [Diapositives de soutenance](docs/slides.pdf)
