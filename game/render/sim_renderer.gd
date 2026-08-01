class_name SimRenderer
extends Node2D

## Couche de rendu. Elle LIT la sim et l'affiche. Elle ne l'écrit jamais,
## ne stocke aucun état de jeu, et pourrait être supprimée sans que la
## simulation cesse de tourner (C1).

const TILE_PX := 16

# --- Ressources --------------------------------------------------------

const TILESET_TERRAIN := preload("res://game/assets/tilesets/terrain.tres")
const SPR_PAWN := preload("res://game/assets/sprites/pawn_idle.tres")

## Indices dans le TileSet Godot. Le user a créé Grass puis Water : si
## l'ordre change dans l'éditeur, ces constantes suivent.
const TERRAIN_SET := 0
const TERRAIN_GRASS := 0
const TERRAIN_WATER := 1

# --- Placeholders ------------------------------------------------------

const COLOR_ROCK := Color("6f6a66")
const COLOR_BLUEPRINT := Color(0.85, 0.85, 0.95, 0.35)
const COLOR_DESIGNATION := Color(1.0, 1.0, 1.0, 0.25)

const STATE_DOT_PX := 3
const STATE_DOT_OFFSET := Vector2(0, -3)
const COLOR_STATE_EATING := Color("d68f4a")
const COLOR_STATE_SLEEPING := Color("59668f")
const COLOR_STATE_FORAGING := Color("6ba43a")
const COLOR_STATE_CHOPPING := Color("a08050")
const COLOR_STATE_BUILDING := Color("c9b458")
const COLOR_STATE_COOKING := Color("e0662b")

const COLOR_NIGHT := Color(0.05, 0.07, 0.18)
const NIGHT_MAX_ALPHA := 0.55

const JITTER_PX := 2.0
const GOLDEN_ANGLE := 2.399963

# --- État --------------------------------------------------------------

var sim: Sim = null

## Le TileMapLayer gère grass et water avec autotile 47-blob. Rock reste
## en aplat dessiné par _draw_rocks() — dette 2b.3.
var _tilemap_ground: TileMapLayer = null
var _tilemap_water: TileMapLayer = null
var _tilemap_source: SimMap = null
var _tilemap_tiles_version: int = -1

var designations: PackedByteArray


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Fond : herbe partout (y compris sous l'eau, dont les bordures sont
	# transparentes et laissent voir l'herbe en dessous).
	_tilemap_ground = TileMapLayer.new()
	_tilemap_ground.tile_set = TILESET_TERRAIN
	_tilemap_ground.show_behind_parent = true
	_tilemap_ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_tilemap_ground)
	# Overlay eau : uniquement les cases WATER.
	_tilemap_water = TileMapLayer.new()
	_tilemap_water.tile_set = TILESET_TERRAIN
	_tilemap_water.show_behind_parent = true
	_tilemap_water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_tilemap_water)


func world_size() -> Vector2:
	if sim == null or sim.map == null:
		return Vector2.ZERO
	return Vector2(sim.map.width, sim.map.height) * TILE_PX


func _draw() -> void:
	if sim == null or sim.map == null:
		return
	_ensure_tilemap()
	_draw_rocks()
	_draw_resources()
	_draw_designations()
	_draw_props()
	_draw_pawns()
	_draw_night()


## Repose les terrains dans le TileMapLayer quand la carte change. Les
## cases rock ne sont pas transmises — dessinées en aplat par _draw_rocks
## tant qu'un vrai tileset rock n'existe pas (dette 2b.3).
func _ensure_tilemap() -> void:
	var m := sim.map
	if _tilemap_source == m and _tilemap_tiles_version == m.tiles_version:
		return
	_tilemap_ground.clear()
	_tilemap_water.clear()
	# Herbe partout où le terrain n'est pas rock (l'eau reçoit aussi de
	# l'herbe en fond : l'overlay water par-dessus la masque avec ses
	# tuiles pleines, et laisse voir l'herbe sous ses bordures transparentes).
	var grass_cells: Array[Vector2i] = []
	var water_cells: Array[Vector2i] = []
	for y in m.height:
		for x in m.width:
			var t := m.tiles[y * m.width + x]
			if t == Tiles.Type.ROCK:
				continue
			grass_cells.append(Vector2i(x, y))
			if t == Tiles.Type.WATER:
				water_cells.append(Vector2i(x, y))
	_tilemap_ground.set_cells_terrain_connect(grass_cells, TERRAIN_SET, TERRAIN_GRASS, false)
	_tilemap_water.set_cells_terrain_connect(water_cells, TERRAIN_SET, TERRAIN_WATER, false)
	_tilemap_source = m
	_tilemap_tiles_version = m.tiles_version


func _draw_rocks() -> void:
	var m := sim.map
	for i in m.tiles.size():
		if m.tiles[i] == Tiles.Type.ROCK:
			var x := m.x_of(i)
			var y := m.y_of(i)
			draw_rect(Rect2(x * TILE_PX, y * TILE_PX, TILE_PX, TILE_PX), COLOR_ROCK)


## Baies seulement. Les arbres sont désormais des Props (cf. _draw_props).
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
		pos.y -= (spr.region.size.y - TILE_PX)
		if not prop.built:
			draw_texture(spr, pos, Color(1, 1, 1, 0.4))
		else:
			draw_texture(spr, pos)
		return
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


func _pawn_position(p: Pawn) -> Vector2:
	var from := Vector2(p.x, p.y)
	if not p.is_moving():
		return from
	var next_i := p.path[p.path_i]
	var to := Vector2(sim.map.x_of(next_i), sim.map.y_of(next_i))
	return from.lerp(to, float(p.move_ticks) / float(Pawn.MOVE_TICKS))


func _jitter(id: int) -> Vector2:
	var a := float(id) * GOLDEN_ANGLE
	return Vector2(cos(a), sin(a)) * JITTER_PX
