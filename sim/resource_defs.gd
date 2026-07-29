class_name ResourceDefs
extends RefCounted

## Source unique pour les ressources, la nutrition et les recettes.
## Ajouter une ressource récoltable ou une recette = modifier ici.

# --- Couleurs des ressources de carte (indexées par Tiles.Res) ---
# NONE n'a pas de couleur : le terrain sous-jacent s'affiche.

static var MAP_COLORS := {
	Tiles.Res.TREE: Color("2b5223"),
	Tiles.Res.BERRY: Color("a8425c"),
}

static func map_color(res: int) -> Color:
	return MAP_COLORS.get(res, Color.TRANSPARENT)

# --- Récolte (indexée par Job.Kind) ---

const FORAGE_TICKS := 30
const CHOP_TICKS := 80

# --- Nutrition ---

const RAW_NUTRITION := 0.45
const MEAL_NUTRITION := 1.0

# --- Recette de cuisine ---

const COOK_TICKS := 70
const COOK_RAW := 2
const COOK_MEALS := 2

# --- Seuil de cueillette automatique ---
## Sous ce stock total (brut + repas), les pawns partent cueillir.

const FORAGE_STOCK_THRESHOLD := 8
