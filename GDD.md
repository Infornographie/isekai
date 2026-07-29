# GDD — Projet Isekai (nom de code à définir)

> **Rôle de ce document :** décrire *ce qu'est le jeu* et *pourquoi*. Il change rarement.
> Ce qui est fait / à faire → `ROADMAP.md`. Où on en est → `STATE.md`.

---

## 1. Pitch

Un colony-sim à la RimWorld dans un cadre Isekai « city-builder » (Slime, Farming Life).
Le joueur incarne un réincarné aux capacités écrasantes qui fonde une communauté et recueille
des êtres de toutes espèces. Le monde extérieur est dur ; le domaine est un refuge.

**En une phrase :** *un jeu sur le fait de devenir inutile — passer de « je fais tout » à
« ma communauté tourne sans moi ».*

---

## 2. Piliers de design

Toute décision future doit être vérifiée contre ces quatre piliers.

### P1 — Le protagoniste est un goulot d'étranglement, pas une solution
Il fait tout mieux que quiconque, mais n'a qu'un corps. La tension ne vient pas de sa
fragilité, mais de **où il choisit d'être**. Chaque intervention personnelle est du temps
non passé ailleurs.

### P2 — L'échelle change la nature du problème, pas sa taille
La progression n'est pas « plus de ressources » mais un changement de rôle :

| Population | Rôle du joueur |
|---|---|
| ~5 | Il fait lui-même |
| ~15 | Il forme et délègue (et accepte une qualité moindre) |
| ~50 | Il construit des infrastructures et de la logistique |
| ~100 | Il conçoit des institutions qui tournent sans lui |

### P3 — Le lien affectif est le système de délégation
L'attachement d'un personnage détermine son **autonomie** : un personnage peu lié exécute
littéralement les ordres ; un personnage profondément lié anticipe, improvise, gère une
crise sans le joueur. Investir dans une relation *est* la façon d'étendre sa portée.

### P4 — Vivre ensemble malgré la différence
Pas d'incompatibilités totales : des **frictions qui se résolvent avec le temps et l'effort**.
Une espèce nocturne n'interdit rien, elle oblige à inventer une équipe de nuit. La méfiance
décroît à mesure que l'autre fait ses preuves. Le ton intérieur est chaleureux.

---

## 3. Systèmes

### 3.1 Simulation (cœur)
Ticks fixes (~10/s), découplés du framerate. Vitesses x1/x3/x10 = plus de ticks par frame.
Pawns autonomes : besoins → scoring d'actions → exécution. Le joueur **peint des intentions**
(désignations à la RimWorld), il ne donne pas d'ordres directs.

### 3.2 Personnages
- Besoins (faim, sommeil ; puis moral, social)
- Compétences : **tout le monde peut tout faire, mal**, avec des courbes très différentes
- Certains sont des **facilitateurs** (ils rendent les autres meilleurs) plutôt que des exécutants
- Le design intéressant est « X n'est bon qu'associé à Y »
- Traits / personnalité (arrive tôt, cf. P3 et P4)

### 3.3 Protagoniste
Stats très supérieures, contrôle direct possible, un seul corps.
Sa présence accélère massivement une tâche — au prix de son absence ailleurs.

### 3.4 Réincarnation
À la mort : choix d'un **pouvoir unique, jamais rechoisissable**.

- **Contrainte forte :** les pouvoirs sont **orthogonaux, pas hiérarchisés**. Chacun *déplace
  le goulot d'étranglement* au lieu d'ajouter de la puissance (l'un règle la nourriture mais
  pas la main-d'œuvre ; l'un donne deux corps mais fragilise ; l'un est inutile au combat mais
  double la vitesse d'apprentissage des autres).
- **Continuité :** chaque incarnation laisse une trace dans le monde (artefact, lignée,
  technique enseignée, culte). La mort n'est jamais une perte sèche.

### 3.5 Passage du temps entre les vies
On ne simule **pas** la colonie en détail. Une **sim abstraite grossière** (vecteur d'état :
population, prospérité, menaces, cohésion + quelques dizaines de ticks de règles macro) produit
une **chronologie d'événements**. Les personnages et le décor de la nouvelle vie sont dérivés
de cette chronologie.

Le joueur ne voit jamais la simulation, seulement ses **fossiles** : un PNJ qui le reconnaît,
une ruine, une rancune, une enfant qui porte un nom familier. Ça doit être *plausible*, pas exact.

### 3.6 Relations
Graphe de relations + scalaire d'affection + lignées.
Les PNJ ont leurs propres préférences, forment des couples entre eux, peuvent refuser, peuvent
partir. Le monde tourne avec ou sans le joueur — c'est ce qui donne du poids à ses absences.

Les enfants prennent un sens fort avec les sauts temporels : les gamins de la première colonie
sont les anciens de la troisième. Fort payoff émotionnel, coût technique dérisoire.

**Stratégie :** implémenter les **données tôt** (graphe, affection, parenté), le **contenu tard**
(événements, dialogues, scènes).

### 3.7 Races et arbres technologiques

Recueillir une espèce ne fait pas qu'ajouter des pawns : ça débloque une branche
de recettes/bâtiments propre à sa culture. Ça transforme P4 en système concret —
accueillir quelqu'un de différent élargit littéralement ce qui est *possible* à
construire, pas seulement qui peut le faire.

#### Trois catégories de races (friction de départ différente, pas de hiérarchie morale)

- **Peuples** — sociables par défaut, friction de départ faible. Ex. : Elfe, Nain, Beastman.
- **Humanoïdes monstrueux** — friction de départ forte (peur, préjugés), fort potentiel
  une fois l'affection montée. Ex. : Gobelin, Orc, Oni.
- **Monstres** — rarement des colons au sens propre, populations minimales voire
  uniques, puissance individuelle élevée. Ex. : Araignée géante, Dragon.

Chaque race porte, en données (`RaceDefs`, symétrique de `BuildingDefs`/`ResourceDefs`,
D43/D44) :
- `catégorie` (peuple / humanoïde monstrueux / monstre)
- `population_cible` (courante / rare / unique)
- `compatibilité_reproduction` (groupes de croisement possibles, cf. 3.6)
- `puissance_individuelle`
- `skill_multipliers` (bonus/malus par catégorie de compétence — pas par action)
- préférences d'environnement (voir couche individuelle plus bas)

Pas d'humains parmi les races jouables : ils restent des adversaires / événements
extérieurs (trope Slime/Farming, cf. §6).

#### Matériaux, recettes, objets avancés (trois couches de déblocage)

| Couche | Débloqué par | Exemple |
|---|---|---|
| Matériau | Inclusion de la race (immédiat) | Bois dispo dès qu'un elfe rejoint |
| Recette | Palier d'affection (voir ci-dessous) | « Lit en bois » devient constructible |
| Objet avancé | Tech/magie (recherche) | Lit enchanté, forge à haute température |

Les recettes restent génériques (« lit », « mur »), jamais un objet par race
(pas de `lit_elfique_à_baldaquin`) : c'est le **matériau** compatible qui porte
la variation (stats de confort, coût, résistance), pas un nouveau nom d'objet.
Un matériau incongru (pain d'épice en mur) reste possible en théorie — le
système ne l'exclut pas en dur, il aura juste des stats ridicules.

#### Paliers d'affection (framework générique, identique pour toute race)

| Palier | Portée | Condition | Débloque |
|---|---|---|---|
| 0 — Présence | Collectif | La race rejoint la colonie | Matériaux de sa culture + recettes de base déjà existantes |
| 1 — Habitat | Collectif | **Tous** les individus vivants de la race ont un logement adapté à leurs préférences, au même moment | Recettes spécifiques (cuisine, objets de confort un cran au-dessus) |
| 2 — Collaboration | Individuel | Affection moyenne des individus franchit un seuil | Bonus de compétence à plein, combos inter-races, autonomie qui monte (P3) |
| 3 — Lien | Individuel | Affection forte d'un pawn précis | Romance, reproduction, lignées (3.6) |

Le palier 1 ne se perd jamais une fois atteint (`milestone_reached`), même si
un individu se retrouve mal logé ensuite — mais l'accès qu'il donne peut être
**suspendu** (voir satisfaction/grève).

#### Satisfaction, grève, départ

Chaque race porte, en plus du palier acquis, une **satisfaction** continue
(moyenne de l'état individuel pertinent — qualité de logement pour le palier 1).
Sous un seuil bas : **grève**, l'accès au palier concerné est suspendu (pas
perdu) jusqu'à ce que la satisfaction remonte au-dessus d'un second seuil,
plus haut que celui de déclenchement (hystérésis, évite le flicker).

Si la grève dure trop longtemps (compteur qui s'incrémente en grève, remis à
zéro hors grève), **tous les individus de la race quittent la colonie**, sauf
ceux retenus par un lien fort (palier 3, romance) avec un autre pawn de la
colonie. Un pawn retenu ainsi ne pardonne rien : sa satisfaction reste basse,
la situation continue de coûter. Si la race entière part, son `milestone_reached`
du palier 1 retombe (plus personne à loger, plus de « tous logés »).

#### Couche individuelle : préférences

Au-delà des préférences de race, chaque pawn a ses propres préférences
d'environnement, calculées comme :

préférence_finale(pawn, axe) = base_individuelle (bruit léger, ex. ±0.1)
+ poids_race(axe) [facteur dominant]
+ poids_traits(axe) [1-2 traits par pawn]


Axes génériques, peu nombreux, pour rester lisibles (pas un axe par matériau) :
confort matériel, luminosité/exposition, densité sociale, température, ordre/propreté.
Le joueur voit un résumé en tags (« préfère : calme, lumière »), jamais les
chiffres bruts. Cette même structure de données sert plus tard à scorer le
sommeil, les affinités sociales (3.6) et l'acceptation de tâches — un seul
système, plusieurs usages (C3).

---

## 4. Contraintes techniques structurantes

### C1 — Séparation stricte simulation / rendu
Les pawns ne sont **pas** des Nodes Godot. Ce sont des entrées dans des tableaux d'un objet
`Sim` (données pures + `tick()`). Le rendu lit l'état et l'affiche.

Bénéfices gratuits : sauvegarde par sérialisation, accéléré/fast-forward, **sim hors-écran de
la colonie abandonnée (3.5)**, tests automatisés, performance.

*C'est le seul effort d'ingénierie à faire dès le jour 1.*

### C2 — Stratégies de passage à l'échelle (~100 pawns en GDScript)
- **Buckets** : à chaque tick, seul 1/N des pawns réévalue sa décision
- **Besoins paresseux** : stocker `last_update_tick`, calculer à la lecture → O(1) au lieu de O(pawns)
- **File de jobs globale avec réservation** : les pawns ne scannent pas le monde, ils tirent
  d'une file alimentée au moment de la désignation

### C3 — Pas d'over-engineering
Pas d'ECS au stade proto. Des tableaux et une boucle. L'over-engineering précoce tue plus de
projets que la dette technique.

---

## 5. Hors périmètre (volontairement reporté)

Combat détaillé · saisons · cartes multiples · système de moral complet ·
monde extérieur dark · génération de map élaborée · contenu narratif écrit.

Ce sont des **couches de profondeur** à poser sur une boucle qui marche déjà.

---

## 6. Références

RimWorld (jobs, désignations, événements) · Dwarf Fortress (émergence, mode Legends) ·
*That Time I Got Reincarnated as a Slime* (arc de délégation) · *Farming Life in Another World* (ton).
