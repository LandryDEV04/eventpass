# Plan de tests et démarche qualité — EventPass

 1. Contexte et rôle qualité
EventPass est une application mobile de gestion des événements et de billetterie sur le campus destinée aux organisateurs, aux participants et au personnel à l'entrée[cite: 1].
En tant que responsable qualité, mon rôle consiste à définir la stratégie de tests, effectuer les vérifications, analyser le code et contrôler les livrables afin que l'application soit fiable, sécurisée et conforme aux règles du projet[cite: 1, 2].

 2. Règles importantes à vérifier par les tests
 Un billet ne peut être validé qu'une seule fois afin d'éviter qu'une même place soit utilisée plusieurs fois à l'entrée[cite: 1].
 Le QR code doit être signé et vérifié par le serveur pour garantir son authenticité et bloquer les billets falsifiés ou invalides[cite: 1].
 Le système ne doit jamais vendre plus de places que la capacité disponible pour un événement[cite: 1].
 Les places libérées doivent être attribuées dans l'ordre de la liste d'attente[cite: 1].
 Si la validation hors ligne suivie d'une synchronisation ultérieure est mise en place, il faudra vérifier que les validations et les données restent cohérentes lorsque la connexion revient[cite: 1].

3. Périmètre technique et organisation des tests
 L'application mobile est développée avec Flutter et BLoC/Cubit, tandis que l'API repose sur Node.js, Express et TypeScript avec MongoDB et Mongoose, selon une architecture propre organisée par fonctionnalités[cite: 1].
 Les tests et vérifications accompagneront l'avancement du dépôt commun (notamment les dossiers `api/test/`, `app/test/`, `docs/` et le pipeline CI dans `.github/workflows/`)[cite: 1, 2].
Chaque modification passera par une branche dédiée et une Pull Request relue, avec des commits réguliers et explicites permettant d'identifier clairement la contribution de chacun[cite: 2].

 4. Collaboration et prochaines étapes qualité
 Identifier les scénarios prioritaires avec Fawzia (API) et Casimir (Application)[cite: 1].
 Valider les parcours utilisateurs, les wireframes et la cohérence UX avec Sandrine (Responsable Produit / UX) afin de vérifier les cas d'erreur, les états vides et l'accessibilité[cite: 1].
 Mettre en place l'automatisation des tests et vérifications via le pipeline CI sur GitHub[cite: 1, 2].
 Contrôler la qualité et la cohérence des livrables finaux dans `docs/` (`design.pdf`, `report.pdf`, `slides.pdf` et `screenshots/`) avant la remise[cite: 2].