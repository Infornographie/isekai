class_name SimRenderer
extends Node2D

## Couche de rendu. Elle LIT la sim et l'affiche. Elle ne l'écrit jamais,
## ne stocke aucun état de jeu, et pourrait être supprimée sans que la
## simulation cesse de tourner (C1).

const TILE_PX := 8

const COLOR_WATER := Color("2f5d8c")
const COLOR_GRASS := Color("55803f")
const COLOR_ROCK := Color("6f6a66")
const COLOR_TREE := Color("2b5223")
const COLOR_BERRY := Color("a8425c")
const COLOR_PAWN := Color("e8d8a0")
const COLOR_PAWN_EDGE := Color("221f1c")
const COLOR_PAWN_EATING := Color("d68f4a")
const COLOR_PAWN_SLEEPING := Color("59668f")
const COLOR_PAWN_FORAGING := Color("6ba43a")
const COLOR_PAWN_CHOPPING := Color("a08050")
const COLOR_DESIGNATION := Color(1.0, 1.0, 1.0, 0.25)
const COLOR_PAWN_BUILDING := Color("c9b458")
const COLOR_BED := Color("8a6a4f")
const COLOR_CAMPFIRE := Color("b5552f")
const COLOR_PAWN_COOKING := Color("e0662b")
const COLOR_BLUEPRINT := Color(0.85, 0.85, 0.95, 0.35)
const PAWN_PX := 5

## Voile de nuit. Teinte froide plutôt que noir pur, et opacité plafonnée :
## une nuit illisible n'est pas une nuit, c'est une pause.
const COLOR_NIGHT := Color(0.05, 0.07, 0.18)
const NIGHT_MAX_ALPHA := 0.55

## Décalage sub-tuile pour que deux pawns sur la même case restent
## distinguables. L'angle d'or écarte au maximum les identifiants
## consécutifs : les pawns 1, 2 et 3 se posent aux trois coins opposés.
const JITTER_PX := 1.5
const GOLDEN_ANGLE := 2.399963

var sim: Sim = null

var _terrain_tex: ImageTexture = null
var _terrain_map: SimMap = null
var _terrain_version: int = -1

## Tuiles désignées par le joueur, lues depuis la sim. Le rendu les
## surligne — la sim ne s'en sert pas visuellement.
var designations: PackedByteArray

func _ready() -> void:
	# Pixels nets : on affiche une image de 1 px par tuile, agrandie.
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func world_size() -> Vector2:
	if sim == null or sim.map == null:
		return Vector2.ZERO
	return Vector2(sim.map.width, sim.map.height) * TILE_PX


func _draw() -> void:
	if sim == null or sim.map == null:
		return
	_ensure_terrain()
	if _terrain_tex != null:
		draw_texture_rect(_terrain_tex, Rect2(Vector2.ZERO, world_size()), false)

	# Surlignage des désignations.
	if designations.size() == sim.map.tiles.size():
		for i in designations.size():
			if designations[i] != 0:
				var dx := float(sim.map.x_of(i)) * TILE_PX
				var dy := float(sim.map.y_of(i)) * TILE_PX
				draw_rect(Rect2(dx, dy, TILE_PX, TILE_PX), COLOR_DESIGNATION)

	# Bâtiments : chantier en transparent, fini en plein.
	for b in sim.buildings.all:
		var bx := float(sim.map.x_of(b.tile)) * TILE_PX
		var by := float(sim.map.y_of(b.tile)) * TILE_PX
		draw_rect(Rect2(bx + 1, by + 1, TILE_PX - 2, TILE_PX - 2), _building_color(b))

	var size := Vector2(PAWN_PX, PAWN_PX)
	var centering := Vector2.ONE * ((TILE_PX - PAWN_PX) * 0.5)
	for p in sim.pawns:
		var pos := _pawn_position(p) * TILE_PX + centering + _jitter(p.id)
		draw_rect(Rect2(pos - Vector2.ONE, size + Vector2(2, 2)), COLOR_PAWN_EDGE)
		draw_rect(Rect2(pos, size), _pawn_color(p))

	# La nuit passe par-dessus tout le monde, pawns compris.
	var d := Clock.darkness(sim.tick_count)
	if d > 0.0:
		var veil := COLOR_NIGHT
		veil.a = d * NIGHT_MAX_ALPHA
		draw_rect(Rect2(Vector2.ZERO, world_size()), veil)


## Le terrain est statique : on ne reconstruit la texture que si la carte
## a changé. Le compteur de version n'a de sens qu'à l'intérieur de la vie
## d'un objet SimMap donné — deux cartes différentes peuvent parfaitement
## porter le même numéro. On compare donc AUSSI l'identité de l'objet.
func _ensure_terrain() -> void:
	var m := sim.map
	if _terrain_tex != null and _terrain_map == m and _terrain_version == m.version:
		return

	var img := Image.create_empty(m.width, m.height, false, Image.FORMAT_RGB8)
	for y in m.height:
		for x in m.width:
			var i := y * m.width + x
			img.set_pixel(x, y, _color_for(m.tiles[i], m.resources[i]))

	_terrain_tex = ImageTexture.create_from_image(img)
	_terrain_map = m
	_terrain_version = m.version


func _color_for(tile_type: int, res: int) -> Color:
	match res:
		Tiles.Res.TREE:
			return COLOR_TREE
		Tiles.Res.BERRY:
			return COLOR_BERRY
	match tile_type:
		Tiles.Type.WATER:
			return COLOR_WATER
		Tiles.Type.ROCK:
			return COLOR_ROCK
		_:
			return COLOR_GRASS


## Position en tuiles, fractionnaire : on interpole entre la tuile occupée
## et la suivante. C'est de la lecture pure — la sim, elle, ne connaît que
## des entiers, et ne saura jamais que ce glissement existe (C1).
func _pawn_position(p: Pawn) -> Vector2:
	var from := Vector2(p.x, p.y)
	if not p.is_moving():
		return from
	var next_i := p.path[p.path_i]
	var to := Vector2(sim.map.x_of(next_i), sim.map.y_of(next_i))
	return from.lerp(to, float(p.move_ticks) / float(Pawn.MOVE_TICKS))


## Décalage stable propre à un pawn : il ne dépend que de l'identifiant,
## donc il ne bouge jamais et ne provoque aucun sautillement quand deux
## pawns se croisent. Purement visuel — la sim l'ignore complètement.
func _jitter(id: int) -> Vector2:
	var a := float(id) * GOLDEN_ANGLE
	return Vector2(cos(a), sin(a)) * JITTER_PX


## Lecture d'état, pas décoration : un carré orange mange, un carré bleu
## dort. C'est le seul moyen de vérifier l'IA à l'œil nu tant qu'il n'y a
## pas d'interface.
func _pawn_color(p: Pawn) -> Color:
	match p.intent:
		Action.Kind.EAT:
			return COLOR_PAWN_EATING if p.busy_ticks > 0 else COLOR_PAWN
		Action.Kind.SLEEP:
			return COLOR_PAWN_SLEEPING
		Action.Kind.FORAGE:
			return COLOR_PAWN_FORAGING
		Action.Kind.CHOP:
			return COLOR_PAWN_CHOPPING
		Action.Kind.BUILD:
			return COLOR_PAWN_BUILDING
		Action.Kind.COOK:
			return COLOR_PAWN_COOKING
	return COLOR_PAWN

func _building_color(b: Building) -> Color:
	if not b.built:
		return COLOR_BLUEPRINT
	return COLOR_CAMPFIRE if b.kind == Building.Kind.CAMPFIRE else COLOR_BED
