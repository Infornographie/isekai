class_name SimMap
extends RefCounted

## Grille de tuiles. Données pures — ne connaît rien du rendu (C1).
##
## Stockage plat en PackedByteArray. Indice = y * width + x.

const WATER_LEVEL := -0.22
const ROCK_LEVEL := 0.38

var width: int = 0
var height: int = 0
var tiles := PackedByteArray()
var resources := PackedByteArray()

## Bloqué par une entité (Prop). Marqué par le registre Props à la
## pose/retrait. Pas sérialisé : reconstruit par Props.rebuild_indexes().
##
## Cette couche existe pour que SimMap.is_walkable() n'ait pas besoin de
## connaître Props — le registre écrit ici, la carte lit, personne ne se
## voit. Même logique que designations (couche parallèle par tuile).
var blocked_by_prop := PackedByteArray()

## 1 si la tuile est désignée par le joueur, 0 sinon.
var designations := PackedByteArray()

## Incrémenté à chaque modification visible. Le rendu s'en sert pour
## savoir s'il doit reconstruire sa texture.
var version: int = 0

## Incrémenté seulement quand la MARCHABILITÉ a pu changer. Cueillir une
## baie ne touche rien à ça ; poser ou retirer un Prop bloquant l'incrémente.
var nav_version: int = 0

## Incrémenté seulement quand les TUILES de terrain (grass/water/rock)
## changent. Sépare le rendu du terrain (statique) des baies et props qui
## se placent au-dessus. Poser une baie ne rebuild pas le TileMap.
var tiles_version: int = 0

func _init(w: int = 0, h: int = 0) -> void:
	if w > 0 and h > 0:
		resize(w, h)


func resize(w: int, h: int) -> void:
	width = w
	height = h
	tiles.resize(w * h)
	resources.resize(w * h)
	designations.resize(w * h)
	blocked_by_prop.resize(w * h)
	tiles.fill(Tiles.Type.GRASS)
	resources.fill(Tiles.Res.NONE)
	designations.fill(0)
	blocked_by_prop.fill(0)
	version += 1
	tiles_version += 1
	nav_version += 1


# --- Accès -------------------------------------------------------------

func index(x: int, y: int) -> int:
	return y * width + x


func x_of(i: int) -> int:
	return i % width


func y_of(i: int) -> int:
	@warning_ignore("integer_division")
	return i / width


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func tile_at(x: int, y: int) -> int:
	return tiles[y * width + x]


func res_at(x: int, y: int) -> int:
	return resources[y * width + x]


func set_tile(x: int, y: int, tile_type: int) -> void:
	var i := y * width + x
	if Tiles.is_walkable(tiles[i]) != Tiles.is_walkable(tile_type):
		nav_version += 1
	tiles[i] = tile_type
	version += 1
	tiles_version += 1


func set_res(x: int, y: int, res: int) -> void:
	var i := y * width + x
	if Tiles.blocks_movement(resources[i]) != Tiles.blocks_movement(res):
		nav_version += 1
	resources[i] = res
	version += 1


## Marque/démarque une tuile comme bloquée par un Prop. Appelée par le
## registre Props, jamais par les actions.
func set_prop_blocked(x: int, y: int, blocked: bool) -> void:
	if not in_bounds(x, y):
		return
	var i := y * width + x
	var was := blocked_by_prop[i] != 0
	if was == blocked:
		return
	blocked_by_prop[i] = 1 if blocked else 0
	nav_version += 1


## Marchabilité effective (terrain + ressources tuile + props).
func is_walkable(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	var i := y * width + x
	if not Tiles.is_walkable(tiles[i]):
		return false
	if Tiles.blocks_movement(resources[i]):
		return false
	if blocked_by_prop[i] != 0:
		return false
	return true


## Marchabilité côté terrain nu — utilisée par Props.place() pour
## décider si une case peut recevoir un Prop (indépendamment de savoir si
## un Prop y est déjà, ce que Props teste séparément via son index).
func is_terrain_walkable(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	return Tiles.is_walkable(tiles[y * width + x])


# --- Génération --------------------------------------------------------

## Génération minimale : terrain + baies. Les arbres sont posés par
## Sim.setup() après cet appel, parce que SimMap n'a pas à connaître Props (C1).
func generate(world_seed: int) -> void:
	var elevation := FastNoiseLite.new()
	elevation.seed = world_seed
	elevation.noise_type = FastNoiseLite.TYPE_PERLIN
	elevation.frequency = 0.045

	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed

	for y in height:
		for x in width:
			var i := y * width + x
			var e := elevation.get_noise_2d(float(x), float(y))

			var tile_type := Tiles.Type.GRASS
			if e < WATER_LEVEL:
				tile_type = Tiles.Type.WATER
			elif e > ROCK_LEVEL:
				tile_type = Tiles.Type.ROCK
			tiles[i] = tile_type

			var res := Tiles.Res.NONE
			if tile_type == Tiles.Type.GRASS and rng.randf() < 0.02:
				res = Tiles.Res.BERRY
			resources[i] = res

	version += 1
	nav_version += 1


func count_res(res: int) -> int:
	var n := 0
	for i in resources.size():
		if resources[i] == res:
			n += 1
	return n


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"w": width,
		"h": height,
		"tiles": tiles,
		"res": resources,
		"desig": designations,
	}


static func from_dict(d: Dictionary) -> SimMap:
	var m := SimMap.new()
	m.width = int(d["w"])
	m.height = int(d["h"])
	m.tiles = d["tiles"]
	m.resources = d["res"]
	if d.has("desig"):
		m.designations = d["desig"]
	else:
		m.designations.resize(m.width * m.height)
		m.designations.fill(0)
	# blocked_by_prop est reconstruit par Props.rebuild_indexes() côté Sim.
	m.blocked_by_prop.resize(m.width * m.height)
	m.blocked_by_prop.fill(0)
	m.version = 1
	m.nav_version = 1
	return m
