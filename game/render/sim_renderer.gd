class_name SimRenderer
extends Node2D

## Couche de rendu. Elle LIT la sim et l'affiche. Elle ne l'écrit jamais,
## ne stocke aucun état de jeu, et pourrait être supprimée sans que la
## simulation cesse de tourner (C1).

const TILE_PX := 16

# --- Sprites -----------------------------------------------------------

const SPR_GRASS := preload("res://game/assets/sprites/grass.tres")
const SPR_PAWN := preload("res://game/assets/sprites/pawn_idle.tres")

# --- Placeholders (tant qu'un sprite manque) ---------------------------

const COLOR_WATER := Color("2f5d8c")
const COLOR_ROCK := Color("6f6a66")
const COLOR_BLUEPRINT := Color(0.85, 0.85, 0.95, 0.35)
const COLOR_DESIGNATION := Color(1.0, 1.0, 1.0, 0.25)

## Marqueur d'état au-dessus du pawn. Placeholder avant les icônes :
## on garde la même palette qu'avant, mais déplacée hors de la silhouette.
const STATE_DOT_PX := 3
const STATE_DOT_OFFSET := Vector2(0, -3)
const COLOR_STATE_EATING := Color("d68f4a")
const COLOR_STATE_SLEEPING := Color("59668f")
const COLOR_STATE_FORAGING := Color("6ba43a")
const COLOR_STATE_CHOPPING := Color("a08050")
const COLOR_STATE_BUILDING := Color("c9b458")
const COLOR_STATE_COOKING := Color("e0662b")

# --- Nuit --------------------------------------------------------------

const COLOR_NIGHT := Color(0.05, 0.07, 0.18)
const NIGHT_MAX_ALPHA := 0.55

# --- Jitter (deux pawns sur la même tuile) -----------------------------

const JITTER_PX := 2.0
const GOLDEN_ANGLE := 2.399963

# --- État --------------------------------------------------------------

var sim: Sim = null

var _terrain_tex: ImageTexture = null
var _terrain_map: SimMap = null
var _terrain_version: int = -1

## Image source de l'herbe, extraite une fois pour toutes.
var _grass_img: Image = null

## Tuiles désignées par le joueur, lues depuis la sim.
var designations: PackedByteArray


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_grass_img = SPR_GRASS.atlas.get_image()


func world_size() -> Vector2:
	if sim == null or sim.map == null:
		return Vector2.ZERO
	return Vector2(sim.map.width, sim.map.height) * TILE_PX


func _draw() -> void:
	if sim == null or sim.map == null:
		return

	_ensure_terrain()
	if _terrain_tex != null:
		draw_texture(_terrain_tex, Vector2.ZERO)

	_draw_resources()
	_draw_designations()
	_draw_props()
	_draw_pawns()
	_draw_night()


## Le terrain est statique : on ne reconstruit la texture que si la carte
## a changé. Le compteur de version n'a de sens qu'à l'intérieur de la vie
## d'un objet SimMap donné — deux cartes différentes peuvent parfaitement
## porter le même numéro. On compare donc AUSSI l'identité de l'objet.
func _ensure_terrain() -> void:
	var m := sim.map
	if _terrain_tex != null and _terrain_map == m and _terrain_version == m.version:
		return

	var w := m.width * TILE_PX
	var h := m.height * TILE_PX
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)

	for y in m.height:
		for x in m.width:
			var i := y * m.width + x
			_blit_tile(img, x, y, m.tiles[i])

	_terrain_tex = ImageTexture.create_from_image(img)
	_terrain_map = m
	_terrain_version = m.version


func _blit_tile(dst: Image, x: int, y: int, tile_type: int) -> void:
	var dst_pos := Vector2i(x * TILE_PX, y * TILE_PX)
	match tile_type:
		Tiles.Type.GRASS:
			dst.blit_rect(_grass_img, Rect2i(SPR_GRASS.region), dst_pos)
		Tiles.Type.WATER:
			dst.fill_rect(Rect2i(dst_pos, Vector2i(TILE_PX, TILE_PX)), COLOR_WATER)
		Tiles.Type.ROCK:
			dst.fill_rect(Rect2i(dst_pos, Vector2i(TILE_PX, TILE_PX)), COLOR_ROCK)


## Arbres et baies. Les sprites peuvent dépasser en hauteur : on ancre en
## bas de tuile pour que la base soit à la bonne case, et le haut peut
## empiéter sur les tuiles nord — c'est ce qui donne du relief.
func _draw_resources() -> void:
	var m := sim.map
	for i in m.resources.size():
		var res := m.resources[i]
		if res == Tiles.Res.NONE:
			continue
		var spr: AtlasTexture = ResourceDefs.map_sprite(res)
		if spr == null:
			continue
		var pos := Vector2(m.x_of(i), m.y_of(i)) * TILE_PX
		pos.y -= (spr.region.size.y - TILE_PX)
		draw_texture(spr, pos)


func _draw_designations() -> void:
	if designations.size() != sim.map.tiles.size():
		return
	for i in designations.size():
		if designations[i] != 0:
			var dx := float(sim.map.x_of(i)) * TILE_PX
			var dy := float(sim.map.y_of(i)) * TILE_PX
			draw_rect(Rect2(dx, dy, TILE_PX, TILE_PX), COLOR_DESIGNATION)


## Props triés par y : les entités du sud passent devant celles du nord.
## Suffit tant qu'on ne mélange pas pawns et props dans le même tri —
## le vrai z-sorting est repoussé (canopée qui déborde ≠ occlusion stricte).
func _draw_props() -> void:
	var m := sim.map
	var sorted := sim.props.all.duplicate()
	sorted.sort_custom(func(a, b): return m.y_of(a.tile) < m.y_of(b.tile))
	for prop in sorted:
		_draw_prop(prop)


func _draw_prop(prop: Prop) -> void:
	var m := sim.map
	var bx := float(m.x_of(prop.tile)) * TILE_PX
	var by := float(m.y_of(prop.tile)) * TILE_PX
	var spr := PropDefs.sprite(prop.kind)
	if spr != null:
		var pos := Vector2(bx, by)
		# Ancrage bas : le sprite peut déborder au nord (canopée).
		pos.y -= (spr.region.size.y - TILE_PX)
		if not prop.built:
			draw_texture(spr, pos, Color(1, 1, 1, 0.4))
		else:
			draw_texture(spr, pos)
		return
	# Placeholder rectangle pour les Props sans sprite (lit, feu).
	var fp := prop.footprint()
	var w := fp.x * TILE_PX - 4
	var h := fp.y * TILE_PX - 4
	var color: Color = COLOR_BLUEPRINT if not prop.built else PropDefs.color(prop.kind)
	draw_rect(Rect2(bx + 2, by + 2, w, h), color)


func _draw_pawns() -> void:
	var centering := Vector2.ONE * ((TILE_PX - SPR_PAWN.region.size.x) * 0.5)
	for p in sim.pawns:
		var pos := _pawn_position(p) * TILE_PX + centering + _jitter(p.id)
		draw_texture(SPR_PAWN, pos)
		_draw_state_dot(p, pos)


## Marqueur d'état au-dessus du pawn. Placeholder : les icônes remplaceront
## ces dots quand la DA arrivera.
func _draw_state_dot(p: Pawn, pawn_pos: Vector2) -> void:
	var color := _state_color(p.intent)
	if color.a == 0.0:
		return
	var center := pawn_pos + Vector2(SPR_PAWN.region.size.x * 0.5, 0) + STATE_DOT_OFFSET
	var half := STATE_DOT_PX * 0.5
	draw_rect(Rect2(center - Vector2.ONE * half, Vector2.ONE * STATE_DOT_PX), color)


func _state_color(intent: int) -> Color:
	match intent:
		Action.Kind.EAT:    return COLOR_STATE_EATING
		Action.Kind.SLEEP:  return COLOR_STATE_SLEEPING
		Action.Kind.FORAGE: return COLOR_STATE_FORAGING
		Action.Kind.CHOP:   return COLOR_STATE_CHOPPING
		Action.Kind.BUILD:  return COLOR_STATE_BUILDING
		Action.Kind.COOK:   return COLOR_STATE_COOKING
	return Color(0, 0, 0, 0)


func _draw_night() -> void:
	var d := Clock.darkness(sim.tick_count)
	if d > 0.0:
		var veil := COLOR_NIGHT
		veil.a = d * NIGHT_MAX_ALPHA
		draw_rect(Rect2(Vector2.ZERO, world_size()), veil)


## Position en tuiles, fractionnaire : on interpole entre la tuile occupée
## et la suivante. La sim, elle, ne connaît que des entiers, et ne saura
## jamais que ce glissement existe (C1).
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
