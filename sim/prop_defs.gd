class_name PropDefs
extends RefCounted

## Source unique pour les types d'entités posées sur la carte.
## Ajouter un type = ajouter une entrée ici + son sprite éventuel.
##
## L'indice dans ALL est la valeur de Prop.Kind — figée, elle part
## dans les sauvegardes.

const _SPR_TREE := preload("res://game/assets/sprites/tree_fir.tres")

static var ALL: Array[Dictionary] = [
	{ # 0 — BED
		"name": "bed",
		"cost": 3,
		"ticks": 90,
		"color": Color("8a6a4f"),
		"footprint": Vector2i(1, 2),
		"walkable": true,
		"natural": false,
		"sprite": null,
	},
	{ # 1 — CAMPFIRE
		"name": "campfire",
		"cost": 5,
		"ticks": 120,
		"color": Color("b5552f"),
		"footprint": Vector2i(1, 1),
		"walkable": false,
		"natural": false,
		"sprite": null,
	},
	{ # 2 — TREE
		"name": "tree",
		"cost": 0,
		"ticks": 0,
		"color": Color("2b5223"),  # secours si le sprite manque
		"footprint": Vector2i(1, 1),
		"walkable": false,
		"natural": true,
		"sprite": _SPR_TREE,
	},
]


static func cost(kind: int) -> int:
	return ALL[kind]["cost"]

static func build_ticks(kind: int) -> int:
	return ALL[kind]["ticks"]

static func color(kind: int) -> Color:
	return ALL[kind]["color"]

static func label(kind: int) -> String:
	return ALL[kind]["name"]

static func footprint(kind: int) -> Vector2i:
	return ALL[kind]["footprint"]

static func walkable(kind: int) -> bool:
	return ALL[kind]["walkable"]

static func natural(kind: int) -> bool:
	return ALL[kind]["natural"]

static func sprite(kind: int) -> AtlasTexture:
	return ALL[kind]["sprite"]

static func count() -> int:
	return ALL.size()


## Kinds constructibles par le joueur (exclut les naturels). Utilisé par
## les brushes : on ne construit pas d'arbres au brush.
static func buildable_count() -> int:
	var n := 0
	for d in ALL:
		if not d["natural"]:
			n += 1
	return n


## Résout un index de brush (0..buildable_count-1) en Kind.
static func buildable_kind(index: int) -> int:
	var seen := 0
	for i in ALL.size():
		if ALL[i]["natural"]:
			continue
		if seen == index:
			return i
		seen += 1
	return -1


## Un lit divise la durée du sommeil par ce facteur.
const BED_SPEED := 2.0
