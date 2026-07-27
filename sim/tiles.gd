class_name Tiles
extends RefCounted

## Constantes de terrain.
## Aucune couleur ici : les couleurs vivent côté rendu (C1).
## Les valeurs numériques sont figées — elles partent dans les sauvegardes.

enum Type {
	WATER = 0,
	GRASS = 1,
	ROCK = 2,
}

enum Res {
	NONE = 0,
	TREE = 1,
	BERRY = 2,
}

## Une seule tuile marchable pour l'instant. Le pathfinding (Jalon 1)
## passera par ici plutôt que de tester les types en dur.
static func is_walkable(tile_type: int) -> bool:
	return tile_type == Type.GRASS

## Une ressource récoltable bloque-t-elle le passage ?
static func blocks_movement(res: int) -> bool:
	return res == Res.TREE
