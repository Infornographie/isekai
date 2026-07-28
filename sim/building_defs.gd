class_name BuildingDefs
extends RefCounted

## Source unique pour les types de bâtiments. Ajouter un type =
## ajouter une entrée ici + son sprite (lot 2b). Rien d'autre à toucher.
##
## L'indice dans ALL est la valeur de Building.Kind — figée, elle part
## dans les sauvegardes.

static var ALL: Array[Dictionary] = [
	{ # 0 — BED
		"name": "bed",
		"cost": 3,
		"ticks": 90,
		"color": Color("8a6a4f"),
	},
	{ # 1 — CAMPFIRE
		"name": "campfire",
		"cost": 5,
		"ticks": 120,
		"color": Color("b5552f"),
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

static func count() -> int:
	return ALL.size()

## Un lit divise la durée du sommeil par ce facteur.
const BED_SPEED := 2.0
