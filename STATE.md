# État du projet — Projet Isekai

> **Rôle de ce document :** point d'entrée pour reprendre le projet dans une nouvelle conversation.
> À lire en premier, avec `GDD.md` (le quoi/pourquoi) et `ROADMAP.md` (le quand).
> **À mettre à jour à la fin de chaque session de travail.**

---

## En bref

| | |
|---|---|
| **Dernière mise à jour** | 2026-07-27 |
| **Phase actuelle** | Production — prototypage |
| **Jalon en cours** | Jalon 1 (proto 0) — lot 1d.ii en cours |
| **Prochaine action** | Lot 1d.iii : cycle jour/nuit visible |

---

## Contexte de travail

- **Équipe :** l'auteur, en solo. Claude en lead prog + conseil design. L'auteur fait tout le reste
  (design, graphismes, décisions).
- **Moteur :** Godot 4 (GDScript). Choisi pour sa légèreté.
- **Langue de travail :** français.

---

## Décisions actées

| # | Décision | Raison |
|---|---|---|
| D1 | Colony-sim type RimWorld en cadre Isekai city-builder | Concept de base |
| D2 | Protagoniste OP mais unique = goulot d'étranglement | Déplace la tension vers la gestion d'attention (P1) |
| D3 | Séparation stricte sim / rendu, pawns ≠ Nodes | Sauvegarde, accéléré, sim hors-écran, tests, perfs (C1) |
| D4 | Ticks fixes découplés du framerate | Vitesses variables + temps visible dès le proto |
| D5 | Réincarnation avec pouvoir unique jamais rechoisissable | Variété de builds, poids de la mort |
| D6 | Pouvoirs orthogonaux, jamais hiérarchisés | Éviter que la run 4 soit déprimante par construction |
| D7 | Temps entre les vies = sim abstraite → chronologie → PNJ | Bien moins coûteux que simuler la colonie ; le joueur ne voit que les fossiles |
| D8 | Complémentarité plutôt qu'incompatibilité entre espèces | Thème du vivre-ensemble (P4) ; frictions résolubles par l'effort |
| D9 | Affection = degré d'autonomie du personnage | Branche le cœur affectif du genre sur la boucle de délégation (P3) |
| D10 | Relations : données tôt, contenu tard | Contraint l'architecture sans ouvrir le gouffre du contenu |
| D11 | Les PNJ forment leurs propres couples et lignées | Le monde tourne sans le joueur ; payoff des sauts temporels |
| D12 | Désignations peintes plutôt qu'ordres directs | Moins cher à implémenter, meilleur modèle |
| D13 | Pas d'ECS au stade proto | L'over-engineering précoce tue plus que la dette technique |
| D14 | Génération de map minimale au proto | C'est un gouffre ; à reprendre quand le reste vit |
| D15 | Arbo de premier niveau = frontière C1 (`sim/` vs `game/`), jamais par type de fichier | L'arborescence doit rendre une violation de C1 visible au premier coup d'œil |
| D16 | Pas de fichier fourre-tout (`utils`, `helpers`, `constants`) ; un dossier naît au 3e fichier | Protège « une logique, un endroit » ; évite les dossiers vides prophétiques |
| D17 | Aucune touche de jeu dans F5-F12 | L'éditeur Godot les réserve et les intercepte en vue embarquée, même si le jeu les mappe |
| D18 | Interface en anglais dès maintenant, i18n fr/en au Jalon 6 | Le HUD actuel est jetable ; câbler `tr()` sur de l'UI de debug serait de l'over-engineering (C3) |
| D19 | Noms de classe courts par défaut, préfixe seulement en cas de collision réelle | Le préfixe systématique est un impôt permanent pour un problème occasionnel ; Godot n'occupe ni `Pawn`, ni `Job`, ni `Need` |
| D20 | `AStarGrid2D` du moteur plutôt qu'un A* maison | C'est un `RefCounted` : aucune violation de C1, et écrire le nôtre serait du sport, pas du travail |
| D21 | Les pawns ne se bloquent jamais entre eux ; superposition réglée côté rendu | La collision entre agents apporte des interblocages et un coût de recalcul au pire moment (Jalon 3), sans servir P1 ni P4 |
| D22 | Constantes de temps extraites dans `Clock` | Les besoins en ont besoin sans connaître `Sim` ; une référence cyclique entre `class_name` est un piège GDScript |
| D23 | Besoin = valeur + pente + tick de référence, jamais décrémenté | Coût nul par tick (C2) ; manger et dormir se modélisent en changeant la pente, sans code d'exception |
| D24 | Le score plancher de la flânerie EST le seuil de déclenchement | Un besoin mobilise le pawn quand il vaut plus cher que de ne rien faire ; aucun seuil magique à régler ailleurs |
| D25 | `nav_version` distincte de `version` sur `SimMap` | Cueillir une baie repeint une tuile sans changer le passage ; sinon chaque repas reconstruit la grille A* |
| D26 | Aucune action ne peut immobiliser un pawn : repli ordonné sur les candidates suivantes | Une cible disparue ou inatteignable doit coûter un changement d'avis, jamais un blocage définitif |
| D27 | `Action` reçoit `Sim` complet ; `sim.gd` référence `Action`, l'inverse passe par un paramètre typé | La contrainte du 1b (référence cyclique GDScript) tombe dès qu'un objet est passé plutôt qu'importé — bien moins coûteux que de propager stock/rng/pathfinder à chaque signature |
| D28 | La file de jobs est LA source d'intentions localisées ; `Action` n'appelle plus `nearest_res` | Un seul mécanisme d'attribution, réservation intégrée, index spatial repoussé au moment où il servira vraiment |
| D29 | Réservation "molle" avec libération automatique après STALE_TICKS | Tolérer les bugs d'IA sans les masquer ; préférable à un log que personne ne lit |
| D30 | Les baies s'auto-postent ; les arbres ne se postent que par désignation du joueur | Deux régimes : survie automatique, production manuelle — le joueur ne micromanage pas la nourriture mais choisit où couper |
| D31 | Un bâtiment est un chantier tant qu'il n'est pas `built` ; le coût est prélevé au début du travail, pas à la pose | Poser un plan doit être gratuit et réversible ; c'est le travail qui engage les ressources |
| D32 | Vérification des moyens à la réservation du job, pas à l'arrivée | Un pawn ne traverse pas la carte pour découvrir qu'il manque du bois ; le repli du D26 joue immédiatement |
| D33 | Le brut ne rassasie qu'à 45 % ; seul le cuisiné remplit | Rend la cuisine structurellement utile plutôt que décorative : la même récolte nourrit deux fois mieux |
| D34 | Les jobs de cuisine sont recalculés périodiquement, pas postés à l'événement | Un feu n'est pas une ressource qui disparaît ; son job dépend d'un état de stock qui change sans cesse |
| D47 | Les arbres tech/recettes sont débloqués par race recueillie, pas par un arbre global unique | Branche P4 (vivre-ensemble) sur un système concret ; réutilise `BuildingDefs`/`ResourceDefs` (D43/D44) sans les repenser |
| D48 | Pas d'humains jouables ; ils restent adversaires/événements extérieurs | Trope Slime/Farming assumé, donne de la couleur au monde extérieur dur |
| D49 | Races en trois catégories (peuples / humanoïdes monstrueux / monstres), sans hiérarchie morale, seulement une friction de départ différente | Cohérent avec P4 ; laisse de la place à des populations très différentes (courante/rare/unique) |
| D50 | Recettes génériques (lit, mur) + matériaux qui portent la variation, jamais un objet par race | Évite l'explosion de contenu ; le système reste fermé et lisible (C3) |
| D51 | Paliers d'affection en 4 niveaux (présence / habitat / collaboration / lien), les deux premiers collectifs, les deux derniers individuels | Réutilise le scalaire d'affection existant (3.6) plutôt qu'un nouveau système ; cohérent avec P2 (l'échelle change la nature du problème) appliqué à une race |
| D52 | Satisfaction de race distincte du palier acquis ; grève = suspension, pas perte ; départ définitif seulement après grève prolongée | Donne une vraie tension de gestion sans punir un incident isolé ; les liens romantiques (palier 3) peuvent retenir des individus malgré tout |

---

## Questions ouvertes

- **Nom de code du projet** — à trouver.
- **Liste des pouvoirs de réincarnation** — reportée volontairement, à traiter vers le Jalon 5.
- Combien de pawns viser réellement au maximum ? (100 est l'hypothèse de travail)
- Le protagoniste est-il contrôlé directement au clavier, ou par ordres prioritaires ?
- Comment le joueur visualise-t-il l'autonomie d'un personnage ? (lisibilité de P3)
- Seuils exacts de satisfaction (déclenchement grève / sortie de grève / durée avant départ) — à calibrer en jeu, pas figés dans le design.
- Liste précise des `skill_multipliers` par race — à faire au moment de l'implémentation (Jalon 5).

---

## Journal des sessions

### 2026-07-27 — Cadrage initial
Définition du concept, des quatre piliers, de l'architecture cible et du découpage en jalons.
Création de `GDD.md`, `ROADMAP.md`, `STATE.md`.
**Décidé :** D1 à D14. **Reporté :** pouvoirs de réincarnation.
**Prochaine étape :** implémenter le squelette du Jalon 0.

### 2026-07-27 — Jalon 0 terminé
Squelette de simulation implémenté et vérifié (Godot 4.7.1) : `Sim` en données pures,
tick fixe découplé du framerate, vitesses, map par bruit, rendu par texture, sauvegarde.
Harnais de tests headless (`tests/verify.gd`, 15 assertions).
**Décidé :** D15 à D18. **Corrigé :** invalidation du cache de terrain (comparaison
d'identité et non de numéro de version).
**Prochaine étape :** Jalon 1.
