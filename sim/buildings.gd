class_name Buildings
extends RefCounted

## Le registre des bâtiments. Même rôle que JobBoard pour les jobs : il
## attribue et retrouve, il n'exécute rien.
##
## Index tuile -> bâtiment : une tuile ne peut en porter qu'un.

var all: Array[Building] = []
var _by_tile := {}
var _next_id: int = 1


## Pose un chantier. Renvoie null si la tuile est prise ou impraticable.
func place(kind: int, tile: int, map: SimMap) -> Building:
	if _by_tile.has(tile):
		return null
	if not map.is_walkable(map.x_of(tile), map.y_of(tile)):
		return null
	var b := Building.new()
	b.id = _next_id
	_next_id += 1
	b.kind = kind
	b.tile = tile
	all.append(b)
	_by_tile[tile] = b
	return b


func at(tile: int) -> Building:
	return _by_tile.get(tile)


func by_id(id: int) -> Building:
	for b in all:
		if b.id == id:
			return b
	return null


func remove(tile: int) -> void:
	var b: Building = _by_tile.get(tile)
	if b == null:
		return
	_by_tile.erase(tile)
	all.erase(b)


## Bâtiment fini, du bon type, libre, le plus proche à vol d'oiseau.
func nearest_free(kind: int, from_x: int, from_y: int, map: SimMap) -> Building:
	var best: Building = null
	var best_d := 1 << 30
	for b in all:
		if b.kind != kind or not b.is_free():
			continue
		var dx := map.x_of(b.tile) - from_x
		var dy := map.y_of(b.tile) - from_y
		var d := dx * dx + dy * dy
		if d < best_d:
			best_d = d
			best = b
	return best


func release(id: int) -> void:
	var b := by_id(id)
	if b != null:
		b.reserved_by = 0


func count_built(kind: int) -> int:
	var n := 0
	for b in all:
		if b.kind == kind and b.built:
			n += 1
	return n


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	var arr := []
	for b in all:
		arr.append(b.to_dict())
	return {"all": arr, "next": _next_id}


static func from_dict(d: Dictionary) -> Buildings:
	var r := Buildings.new()
	r._next_id = int(d["next"])
	for bd in d["all"]:
		var b := Building.from_dict(bd)
		r.all.append(b)
		r._by_tile[b.tile] = b
	return r
