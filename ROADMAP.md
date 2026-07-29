# Roadmap — Projet Isekai

> **Rôle de ce document :** la liste ordonnée de ce qu'on construit.
> Chaque jalon a un **critère de succès vérifiable** — si le critère n'est pas atteint,
> on ne passe pas au suivant, on corrige ou on abandonne l'approche.
>
> Statuts : `à faire` · `en cours` · `fait` · `abandonné`

---

## Jalon 0 — Squelette de simulation `fait`

**Objectif :** poser la fondation architecturale (C1). Rien de jouable.

- [x] Objet `Sim` : données pures, aucune dépendance au rendu
- [x] Boucle de tick fixe (~10/s) découplée du framerate
- [x] Vitesses x1 / x3 / x10 / pause
- [x] Grille + génération de map minimale (bruit Perlin, 3 types de tuiles, 2 ressources)
- [x] Rendu minimal : carrés colorés lisant l'état de `Sim`
- [x] Sérialisation / désérialisation de `Sim` (sauvegarde)

**Critère de succès :** la sim tourne, on peut la sauvegarder, la recharger, et l'accélérer.
**Atteint** — 15 assertions headless + validation visuelle. Découplage framerate mesuré :
10 s simulées donnent 99-100 ticks à 20, 60 et 144 fps.

---

## Jalon 1 — Proto 0 : « est-ce que ça a l'air vivant ? » `en cours`

**Objectif :** valider que regarder des pawns autonomes est intéressant.

### Lot 1a — Déplacement `fait`
- [x] Structure `Pawn` (données pures) + sérialisation
- [x] Pathfinding A* sur grille (`AStarGrid2D`)
- [x] Rendu des pawns avec interpolation entre tuiles
- [x] Validé à l'écran

### Lot 1b — Besoins et décision `en cours`
- [x] Besoins : faim, sommeil (calcul paresseux, cf. C2)
- [x] IA utilitaire : scoring des actions disponibles, prise de la meilleure
- [x] Actions manger / dormir
- [x] Suppression de l'échafaudage `Sim._wander()` (dette du lot 1a)
- [x] Repli ordonné quand une action ne peut pas démarrer
- [x] Repousse des baies et désynchronisation des besoins à la naissance
- [x] Validé à l'écran

### Lot 1c — Travail `en cours`

**1c.i — Ressources et stock `fait`**
- [x] Stock global (nourriture, bois) sur Sim, sérialisé
- [x] Action `FORAGE` : récolter une baie et déposer au stock
- [x] Manger consomme au stock, plus sur la carte
- [x] HUD affiche le stock

**1c.ii — File de jobs et bûcheronnage `fait`**
- [x] File de jobs globale avec réservation
- [x] `FORAGE` passe par la file (fin des ruées)
- [x] Balayage périodique des jobs bloqués
- [x] Job « couper du bois »

**1c.iii — Désignations `fait`**
- [x] Le joueur peint une zone (clic gauche) / annule (clic droit)
- [x] Les jobs correspondants entrent dans la file
- [x] Surlignage visuel des tuiles désignées
- [x] Validé à l'écran

**Culture des baies** — devenue optionnelle : la repousse automatique du lot 1b tient à 5-50 pawns. Reportée au Jalon 2 ou 3 si le stock devient insuffisant à grande échelle.

### Lot 1d — Vie `en cours`

**1d.i — Construction et lits `fait`**
- [x] Bâtiments persistants (chantier → construit), sérialisés
- [x] Job « construire », coût en bois prélevé au début du travail
- [x] Pinceau de construction (`B`), pose et annulation
- [x] Lits : réservation, sommeil deux fois plus rapide
- [x] Validé à l'écran

**1d.ii — Cuisine `fait`**
- [x] Feu de camp constructible
- [x] Job « cuisiner » : rations brutes → repas
- [x] Manger un repas rassasie mieux que du brut
- [x] Validé à l'écran

**1d.iii — Jour et nuit `à faire`**
- [ ] Cycle jour/nuit visible au rendu
- [ ] Le sommeil suit la nuit plutôt que la seule fatigue

**Démolition d'un bâtiment fini ne rend pas le bois** — récupération partielle à voir au Jalon 3 avec la logistique.

**Critère de succès : regarder l'écran deux minutes sans rien faire et trouver ça intéressant.**

---

## Jalon 2 — Proto 1 : « est-ce que déléguer est fun ? » `à faire`

**Objectif :** valider le pilier P1. C'est le jalon décisif du projet.

- [ ] Protagoniste : contrôle direct, stats ~x10, un seul corps
- [ ] Sa présence accélère massivement une tâche
- [ ] Événement aléatoire amenant un nouveau pawn
- [ ] 2-3 traits distinctifs créant une friction résoluble (P4)
- [ ] Compétences par pawn avec courbes de progression différenciées

**Critère de succès : ressentir la tension de devoir choisir où être.**

> **Si ce jalon échoue, le concept est à revoir — pas à étoffer.**

---

## Jalon 3 — Montée en échelle `à faire`

**Objectif :** valider le pilier P2 (le problème change de nature).

- [ ] Buckets de décision, profilage, tenir ~50 pawns
- [ ] Stockage et logistique d'approvisionnement
- [ ] Postes de travail / cuisine (la préparation de repas ne passe plus à la main)
- [ ] Formation : un pawn peut apprendre d'un autre
- [ ] Équipes / assignation de rôles
- [ ] Invalidation ponctuelle du `Pathfinder` au lieu de la reconstruction complète (dette du lot 1a)
- [ ] Index spatial DANS la file de jobs si elle grossit trop (le scan carte a été résolu au lot 1c.ii)

**Critère de succès :** à 50 pawns, la gestion ressemble à un métier différent de celle à 15.

---

## Jalon 4 — Relations et autonomie `à faire`

**Objectif :** brancher P3 sur la boucle de délégation.

- [ ] Graphe de relations + scalaire d'affection (données d'abord)
- [ ] **Autonomie indexée sur l'attachement** : exécution littérale → initiative → gestion de crise
- [ ] Relations entre PNJ, couples, refus, départs
- [ ] Lignées et enfants, héritage de traits
- [ ] Personnalités influençant les préférences de travail et les affinités

**Critère de succès :** s'absenter volontairement d'une zone parce qu'on fait confiance à quelqu'un.

---

## Jalon 5 — Mort et réincarnation `à faire`

**Objectif :** boucler la structure méta.

- [ ] Mort du protagoniste
- [ ] Sim abstraite du temps écoulé (vecteur d'état + règles macro → chronologie)
- [ ] Génération de personnages « fossiles » depuis la chronologie
- [ ] Choix d'un pouvoir unique jamais rechoisissable
- [ ] Premier lot de 4-5 pouvoirs **orthogonaux** (déplacement du goulot, pas ajout de puissance)
- [ ] Traces persistantes d'une vie à l'autre (artefacts, lignées, techniques)
- [ ] Recettes à deux tiers : base (protagoniste, toujours dispo) / tradition (par race, qualité supérieure sur le même objet)
- [ ] Champ `unlocked_by_race` + `min_affection` sur `BuildingDefs`/`ResourceDefs`
- [ ] Au moins un combo inter-races en test
- [ ] `RaceDefs` : catégorie, population cible, compatibilité de reproduction, puissance individuelle, skill_multipliers, préférences d'environnement
- [ ] Recettes à deux tiers : base (protagoniste, toujours dispo) / tradition (par race, via matériau, pas objet dédié)
- [ ] Champ `unlocked_by_race` sur `BuildingDefs`/`ResourceDefs` (matériaux)
- [ ] Paliers d'affection génériques (présence / habitat / collaboration / lien) + satisfaction/grève/départ
- [ ] Préférences individuelles (base + poids race + poids traits) sur quelques axes génériques
- [ ] Premières races implémentées : Elfe, Nain, Beastman (base) puis Gobelin, Orc, Oni (monstrueux), Araignée géante, Dragon (uniques)
- [ ] Au moins un combo de recette inter-races en test

**Critère de succès :** la seconde vie donne envie *à cause* de la première, pas malgré elle.

---

## Jalon 6 — Vertical slice `à faire`

- [ ] Direction artistique et sprites
- [ ] UI propre
- [ ] Son
- [ ] Événements aléatoires variés
- [ ] Une session de 30 min complète et satisfaisante

---

## Backlog (non planifié)

Combat · arbre technologique · saisons · cartes multiples · moral complet · monde extérieur dark ·
génération de map élaborée · contenu narratif écrit · modding.
