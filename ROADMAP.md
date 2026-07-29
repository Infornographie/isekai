# Roadmap — Projet Isekai

> **Rôle de ce document :** la liste ordonnée de ce qu'on construit.
> Chaque jalon a un **critère de succès vérifiable** — si le critère n'est pas atteint,
> on ne passe pas au suivant, on corrige ou on abandonne l'approche.
>
> Statuts : `à faire` · `en cours` · `fait` · `abandonné`

---

## Jalon 0 — Squelette de simulation `fait`

Fondation architecturale (C1) : `Sim` en données pures, tick fixe découplé du framerate,
vitesses x1/x3/x10/pause, grille Perlin, rendu par texture, sérialisation complète.
15 assertions headless. Découplage framerate vérifié à 20, 60 et 144 fps.

---

## Jalon 1 — Proto 0 : « est-ce que ça a l'air vivant ? » `fait`

Pawns autonomes : pathfinding A*, besoins paresseux (faim, sommeil), IA utilitaire avec
repli ordonné, file de jobs avec réservation. Cueillette, bûcheronnage, construction
(lits, feu de camp), cuisine (brut → repas), désignations peintes, cycle jour/nuit.
La boucle cueillir → cuisiner → manger et couper → construire → mieux dormir tourne
sans intervention. 29 assertions headless.

---

## Jalon 2 — Architecture extensible + lisibilité `à faire`

**Objectif :** rendre le projet extensible et lisible avant d'ajouter du contenu.

### Lot 2a — Architecture extensible `fait`
- [x] Définitions de bâtiments en données (`BuildingDefs`) : coût, durée, couleur
- [x] Définitions de ressources et recettes au même endroit (`ResourceDefs`)
- [x] Découper `action.gd` : un fichier par type d'action (`sim/actions/`)
- [x] Le renderer lit les définitions au lieu de coder ses couleurs en dur
- [x] Le HUD et les brushes lisent le registre au lieu d'énumérer les types

### Lot 2b — Placeholder graphique `à faire`
- [ ] Passer à 16 ou 32 px par tuile
- [ ] Sprites placeholder reconnaissables (bonhomme, arbre, lit, feu, baie)
- [ ] Info d'état visible au-dessus du pawn (icône ou barre), plus encodée dans la couleur
- [ ] Pipeline de sprites posée (chargement depuis les définitions)

**Critère de succès :** ajouter un nouveau type de bâtiment en touchant UN fichier de définition + son sprite.

### Lot 2c — Contenu minimal `à faire`
- [ ] 2-3 nouvelles activités ou bâtiments via la nouvelle archi (à définir le moment venu)
- [ ] Suffisamment de choses à gérer pour que l'absence du protagoniste se fasse sentir au Jalon 3

**Critère de succès :** ajouter un nouveau type de bâtiment en touchant UN fichier de définition + son sprite.

---

## Jalon 3 — Proto 1 : « est-ce que déléguer est fun ? » `à faire`

**Objectif :** valider le pilier P1. C'est le jalon décisif du projet.

> **Prérequis :** l'archi du Jalon 2 doit permettre d'ajouter du contenu
> sans toucher six fichiers. Le protagoniste a besoin d'un monde assez riche
> pour que son absence se fasse sentir — 2-3 activités supplémentaires seront
> ajoutées via la nouvelle archi avant d'attaquer le contrôle direct.

- [ ] Protagoniste : contrôle direct, stats ~x10, un seul corps
- [ ] Sa présence accélère massivement une tâche
- [ ] Événement aléatoire amenant un nouveau pawn
- [ ] 2-3 traits distinctifs créant une friction résoluble (P4)
- [ ] Compétences par pawn avec courbes de progression différenciées

**Critère de succès : ressentir la tension de devoir choisir où être.**

> **Si ce jalon échoue, le concept est à revoir — pas à étoffer.**

---

## Jalon 4 — Montée en échelle `à faire`

**Objectif :** valider le pilier P2 (le problème change de nature).

- [ ] Buckets de décision, profilage, tenir ~50 pawns
- [ ] Stockage et logistique d'approvisionnement
- [ ] Postes de travail / cuisine (la préparation de repas ne passe plus à la main)
- [ ] Formation : un pawn peut apprendre d'un autre
- [ ] Équipes / assignation de rôles
- [ ] Invalidation ponctuelle du `Pathfinder` au lieu de la reconstruction complète (dette du lot 1a)

**Critère de succès :** à 50 pawns, la gestion ressemble à un métier différent de celle à 15.

---

## Jalon 5 — Relations et autonomie `à faire`

**Objectif :** brancher P3 sur la boucle de délégation.

- [ ] Graphe de relations + scalaire d'affection (données d'abord)
- [ ] **Autonomie indexée sur l'attachement** : exécution littérale → initiative → gestion de crise
- [ ] Relations entre PNJ, couples, refus, départs
- [ ] Lignées et enfants, héritage de traits
- [ ] Personnalités influençant les préférences de travail et les affinités

**Critère de succès :** s'absenter volontairement d'une zone parce qu'on fait confiance à quelqu'un.

---

## Jalon 6 — Mort et réincarnation `à faire`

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

## Jalon 7 — Vertical slice `à faire`

- [ ] Direction artistique et sprites
- [ ] UI propre
- [ ] Son
- [ ] Événements aléatoires variés
- [ ] Une session de 30 min complète et satisfaisante

---

## Backlog (non planifié)

Combat · arbre technologique · saisons · cartes multiples · moral complet · monde extérieur dark ·
génération de map élaborée · contenu narratif écrit · modding · index spatial dans la file de jobs.
