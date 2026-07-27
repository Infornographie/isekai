# État du projet — Projet Isekai

> **Rôle de ce document :** point d'entrée pour reprendre le projet dans une nouvelle conversation.
> À lire en premier, avec `GDD.md` (le quoi/pourquoi) et `ROADMAP.md` (le quand).
> **À mettre à jour à la fin de chaque session de travail.**

---

## En bref

| | |
|---|---|
| **Dernière mise à jour** | 2026-07-27 |
| **Phase actuelle** | Pré-production — conception |
| **Jalon en cours** | Jalon 0 (squelette de simulation) — pas encore commencé |
| **Prochaine action** | Écrire la structure `Sim`, la boucle de tick, les besoins paresseux et la file de jobs |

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

---

## Questions ouvertes

- **Nom de code du projet** — à trouver.
- **Liste des pouvoirs de réincarnation** — reportée volontairement, à traiter vers le Jalon 5.
- Combien de pawns viser réellement au maximum ? (100 est l'hypothèse de travail)
- Le protagoniste est-il contrôlé directement au clavier, ou par ordres prioritaires ?
- Comment le joueur visualise-t-il l'autonomie d'un personnage ? (lisibilité de P3)

---

## Journal des sessions

### 2026-07-27 — Cadrage initial
Définition du concept, des quatre piliers, de l'architecture cible et du découpage en jalons.
Création de `GDD.md`, `ROADMAP.md`, `STATE.md`.
**Décidé :** D1 à D14. **Reporté :** pouvoirs de réincarnation.
**Prochaine étape :** implémenter le squelette du Jalon 0.
