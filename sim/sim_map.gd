class_name SimMap
extends RefCounted

## Grille de tuiles. Données pures — ne connaît rien du rendu (C1).
##
## Stockage plat en PackedByteArray : compact, sérialisable tel quel,
## et évite des milliers d'objets. Indice = y * width + x.

const WATER_LEVEL := -0.22
const ROCK_LEVEL := 0.38

var width: int = 0
var height: int = 0
var tiles := PackedByteArray()
var resources := PackedByteArray()

## Incrémenté à chaque modification visible. Le rendu s'en sert pour savoir
## s'il doit reconstruire sa texture, au lieu de la refaire chaque frame.
var version: int = 0

## Incrémenté seulement quand la MARCHABILITÉ a pu changer. Cueillir une
## baie repeint une tuile sans rien changer au passage : sans ce second
## compteur, chaque repas reconstruirait la grille A* entière.
var nav_version: int = 0


func _init(w: int = 0, h: int = 0) -> void:
	if w > 0 and h > 0:
		resize(w, h)


func resize(w: int, h: int) -> void:
	width = w
	height = h
	tiles.resize(w * h)
	resources.resize(w * h)
	tiles.fill(Tiles.Type.GRASS)
	resources.fill(Tiles.Res.NONE)
	version += 1
	nav_version += 1


# --- Accès -------------------------------------------------------------

func index(x: int, y: int) -> int:
	return y * width + x


## Inverses de index(). La division entière est volontaire.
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


func set_res(x: int, y: int, res: int) -> void:
	var i := y * width + x
	if Tiles.blocks_movement(resources[i]) != Tiles.blocks_movement(res):
		nav_version += 1
	resources[i] = res
	version += 1


func is_walkable(x: int, y: int) -> bool:
	if not in_bounds(x, y):
		return false
	var i := y * width + x
	return Tiles.is_walkable(tiles[i]) and not Tiles.blocks_movement(resources[i])


# --- Génération --------------------------------------------------------

## Génération minimale et volontairement bête (D14).
## Deux bruits de Perlin : altitude (eau / herbe / roche) et densité de forêt.
## Entièrement déterministe à partir de la graine.
func generate(world_seed: int) -> void:
	var elevation := FastNoiseLite.new()
	elevation.seed = world_seed
	elevation.noise_type = FastNoiseLite.TYPE_PERLIN
	elevation.frequency = 0.045

	var forest := FastNoiseLite.new()
	forest.seed = world_seed + 1337
	forest.noise_type = FastNoiseLite.TYPE_PERLIN
	forest.frequency = 0.09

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
			if tile_type == Tiles.Type.GRASS:
				if forest.get_noise_2d(float(x), float(y)) > 0.15 and rng.randf() < 0.55:
					res = Tiles.Res.TREE
				elif rng.randf() < 0.02:
					res = Tiles.Res.BERRY
			resources[i] = res

	version += 1
	nav_version += 1


## Compte les tuiles d'un type — utile pour les tests et le debug.
func count_res(res: int) -> int:
	var n := 0
	for i in resources.size():
		if resources[i] == res:
			n += 1
	return n

## Ressource la plus proche à vol d'oiseau, ou -1. La distance n'est pas
## celle du chemin : le pawn peut viser une baie de l'autre côté d'un lac.
## Le calcul de chemin échouera, il redécidera. Pas de quoi payer un A*
## par candidat.
##
## DETTE (nommée) : balayage complet de la carte. Indolore à 6144 tuiles
## et 5 pawns, intenable à 100. La file de jobs (lot 1c) puis un index
## spatial (Jalon 3) le remplaceront.
func nearest_res(res: int, from_x: int, from_y: int) -> int:
	var best := -1
	var best_d := 1 << 30
	for i in resources.size():
		if resources[i] != res:
			continue
		var dx := x_of(i) - from_x
		var dy := y_of(i) - from_y
		var d := dx * dx + dy * dy
		if d < best_d:
			best_d = d
			best = i
	return best


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"w": width,
		"h": height,
		"tiles": tiles,
		"res": resources,
	}


static func from_dict(d: Dictionary) -> SimMap:
	var m := SimMap.new()
	m.width = int(d["w"])
	m.height = int(d["h"])
	m.tiles = d["tiles"]
	m.resources = d["res"]
	m.version = 1
	m.nav_version = 1
	return m
