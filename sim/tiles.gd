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

## Depuis le lot 2b.1, les arbres ne sont plus des ressources-tuile mais
## des entités (Prop). Ne reste que la baie — 1 tuile, respawn, pas de
## footprint : le régime tuile lui convient.
enum Res {
	NONE = 0,
	BERRY = 1,
}

## Une seule tuile marchable pour l'instant.
static func is_walkable(tile_type: int) -> bool:
	return tile_type == Type.GRASS


## Une ressource récoltable bloque-t-elle le passage ?
## Actuellement aucune (les arbres ont migré vers Prop). Fonction gardée
## pour de futures ressources bloquantes tuile (ronces, glace).
static func blocks_movement(_res: int) -> bool:
	return false
