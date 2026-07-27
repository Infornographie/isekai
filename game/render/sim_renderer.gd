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

var sim: Sim = null

var _terrain_tex: ImageTexture = null
var _terrain_map: SimMap = null
var _terrain_version: int = -1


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

	# Jalon 1 : les pawns se dessineront ici, par-dessus le terrain.
	# for p in sim.pawns: draw_rect(...)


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
