# Plan de tests et organisation QA — EventPass

Projet : EventPass (T8 — billetterie et événements du campus)
Responsable QA : Mariatou Bonkoungou
Équipe : Landry (dépôt / tech lead), Fawzia (API), Casimir (app mobile), Sandrine (produit / UX)

## 1. But du document

Poser les cas de test et la méthode de vérification pour EventPass (mobile en Flutter avec BLoC/Cubit, API en Node.js / Express / TypeScript, base MongoDB / Mongoose).

On couvre à la fois les parcours utilisateur de base et les points sensibles côté serveur : validation unique des billets, contrôle de signature des QR codes, gestion des places et files d'attente, et comportement hors ligne.

## 2. Tests des règles serveur

| ID | Règle | Scénario | Résultat attendu | Type | Priorité |
|----|-------|----------|------------------|------|----------|
| T01 | Validation unique | Scanner deux fois le même billet valide | 1er scan accepté, 2e refusé (billet déjà utilisé) | Intégration API | Haute |
| T02 | Validation unique | Deux requêtes de validation envoyées en même temps sur le même billet | Une seule entrée créée dans `checkIns`, pas de doublon | Intégration API | Haute |
| T03 | QR signé | Scanner un QR code dont le contenu a été modifié | Refusé, billet signalé comme invalide | Intégration API | Haute |
| T04 | QR signé | Scanner un QR code forgé ou signé avec une mauvaise clé | Refusé, signature invalide | Unitaire + Intégration | Haute |
| T05 | QR signé | Scanner un QR code valide mais lié à un autre événement | Refusé, événement non correspondant | Intégration API | Haute |
| T06 | Pas de survente | 1 place restante et 2 inscriptions lancées en même temps | 1 place confirmée, l'autre refusée ou mise en liste d'attente | Intégration API | Haute |
| T07 | Pas de survente | Demande d'inscription sur un événement déjà complet | Refus ou passage en liste d'attente selon la règle | Intégration API | Haute |
| T08 | Pas de survente | Plusieurs inscriptions envoyées sur un événement à capacité limitée | Le nombre de billets ne dépasse jamais la capacité | Intégration API | Haute |
| T09 | Liste d'attente | Annulation d'une place confirmée avec 3 personnes en attente | Le 1er passe confirmé, les 2 autres gardent leur rang | Intégration API | Haute |
| T10 | Liste d'attente | Deux annulations à la suite sur une file d'attente | Les 1er et 2e sont promus dans l'ordre d'arrivée | Intégration API | Moyenne |
| T11 | Hors ligne | Validation d'un billet sans connexion puis retour du réseau | Gardé en attente (outbox) puis synchronisé une seule fois | Intégration + E2E | Moyenne |
| T12 | Hors ligne | Validation hors ligne d'un billet déjà validé en ligne ailleurs | Conflit géré à la synchro, pas de double validation | Intégration | Moyenne |
| T13 | Hors ligne | Coupure réseau pendant la synchronisation | Pas de perte ni de doublon, reprise à la reconnexion | Intégration | Moyenne |

## 3. Tests fonctionnels (app + API)

| ID | Fonctionnalité | Scénario | Résultat attendu | Type | Priorité |
|----|----------------|----------|------------------|------|----------|
| T20 | Catalogue | Ouverture de la liste des événements | Titre, date, club et places restantes visibles pour chaque événement | Widget / E2E | Haute |
| T21 | Filtres | Filtrage par club, date ou gratuit/payant | Affichage limité aux événements correspondants | Widget + API | Moyenne |
| T22 | Liste vide | Aucun événement disponible | Message d'état vide clair, pas de crash | Widget | Moyenne |
| T23 | Inscription gratuite | Inscription à un événement gratuit ouvert | Inscription confirmée et billet généré | Intégration + E2E | Haute |
| T24 | Places limitées | Inscription sur un événement avec des places libres | Confirmation et mise à jour du compteur de places | Intégration | Haute |
| T25 | Doublon inscription | Deux inscriptions au même événement avec le même compte | Deuxième inscription refusée | Intégration | Haute |
| T26 | Billet QR | Ouverture du billet après inscription | QR code visible et lié au bon participant / événement | Widget / E2E | Haute |
| T27 | Scan entrée | Scan d'un billet valide par le personnel | Validation ok et présence ajoutée dans `checkIns` | E2E | Haute |
| T28 | Suivi organisateur | Consultation du tableau de bord d'un événement | Chiffres inscrits/présents alignés avec `tickets` et `checkIns` | Intégration + Widget | Moyenne |

## 4. Droits d'accès et sécurité

| ID | Scénario | Résultat attendu | Priorité |
|----|----------|------------------|----------|
| T30 | Participant qui appelle la route de validation/scan | Refus (`403`) | Haute |
| T31 | Participant qui tente d'ouvrir le tableau de bord organisateur | Refus (`403`) | Haute |
| T32 | Organisateur qui tente de modifier/supprimer l'événement d'un autre club | Refus (`403`) | Haute |
| T33 | Appel d'une route protégée sans token ou avec token expiré | Refus (`401`) | Haute |
| T34 | Données manquantes ou mauvais type envoyé à l'API | Erreur `400` avec message clair | Moyenne |

## 5. Outils et dossiers prévus

À valider avec Fawzia et Casimir :

| Niveau | Ce qu'on couvre | Outils | Dossier |
|--------|----------------|--------|---------|
| Unitaire API | Signature QR, calcul des places, logique file d'attente | Jest | `api/test/unit/` |
| Intégration API | Endpoints, concurrence, base de test | Jest + Supertest + MongoDB test | `api/test/integration/` |
| Unitaire / Widget App | BLoC/Cubit, écrans (liste, billet, scan, tableau de bord) | `flutter_test`, `bloc_test` | `app/test/` |
| Bout en bout App | Parcours participant et contrôle à l'entrée | `integration_test` | `app/integration_test/` |

## 6. Quand on considère que c'est prêt

- Tous les tests de priorité Haute passent.
- T01 à T10 couverts par des tests automatisés.
- Aucun bug bloquant ou majeur ouvert.
- Pipeline CI vert sur `main`.

## 7. CI (`.github/workflows/ci.yml`)

Sur chaque PR et chaque push sur `main` :
1. Installation des dépendances (API et Flutter).
2. Lint (`ESLint` sur l'API, `flutter analyze` sur l'app).
3. Tests unitaires et d'intégration de l'API.
4. Tests Flutter.
5. Vérification du build.
6. Merge bloqué si une étape casse.

## 8. Bugs et répartition

Suivi des bugs :
- Ouvrir une issue GitHub avec : étapes pour reproduire, résultat obtenu, résultat attendu, capture d'écran si besoin.
- Labels : `bloquant`, `majeur`, `mineur`.
- Toujours passer par une branche dédiée et une PR relue.

Répartition prévue :
- Fawzia : endpoints API, règles métier serveur, droits, tests API.
- Casimir : écrans Flutter, BLoC/Cubit, scan QR, hors ligne, tests app.
- Sandrine : parcours UX, états vides/erreurs, lisibilité des écrans.
- Mariatou : plan de tests, suivi des cas et bugs, CI, vérification des livrables.
- Landry : gestion du dépôt, relecture des PRs, coordination.

## 9. Avant la remise finale

- `docs/design.pdf` à jour
- `docs/report.pdf` complet et relu
- `docs/slides.pdf` prêt
- `docs/screenshots/` avec les captures des écrans principaux
- `README.md` avec les commandes pour lancer l'API, l'app et les tests
- Aucun secret, clé API, mot de passe ou fichier inutile dans le dépôt