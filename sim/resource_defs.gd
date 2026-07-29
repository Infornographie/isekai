class_name ResourceDefs
extends RefCounted

## Source unique pour les ressources, la nutrition et les recettes.
## Ajouter une ressource récoltable ou une recette = modifier ici.

# --- Sprites de ressources de carte (indexées par Tiles.Res) -----------
# Chaque sprite est un AtlasTexture .tres découpé dans l'éditeur.
# Les sprites peuvent dépasser TILE_PX en hauteur — le renderer les ancre
# en bas de tuile pour que la base soit à la bonne case.

static var MAP_SPRITES := {
	Tiles.Res.TREE: preload("res://game/assets/sprites/tree_fir.tres"),
	Tiles.Res.BERRY: preload("res://game/assets/sprites/berry.tres"),
}

static func map_sprite(res: int) -> Texture2D:
	return MAP_SPRITES.get(res)

# --- Récolte (indexée par Job.Kind) ------------------------------------

const FORAGE_TICKS := 30
const CHOP_TICKS := 80

# --- Nutrition ---------------------------------------------------------

const RAW_NUTRITION := 0.45
const MEAL_NUTRITION := 1.0

# --- Recette de cuisine ------------------------------------------------

const COOK_TICKS := 70
const COOK_RAW := 2
const COOK_MEALS := 2

# --- Seuil de cueillette automatique -----------------------------------
## Sous ce stock total (brut + repas), les pawns partent cueillir.

const FORAGE_STOCK_THRESHOLD := 8
