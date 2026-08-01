class_name Props
extends RefCounted

## Le registre des entités (Prop). Il attribue, retrouve, marque la
## marchabilité sur la carte — il n'exécute rien.
##
## Index inverse tuile→Prop : chaque case du footprint pointe vers son
## Prop. Une tuile ne porte qu'un Prop.

var all: Array[Prop] = []
var _by_tile := {}
var _next_id: int = 1


## Pose un Prop. Renvoie null si une tuile du footprint est prise ou
## impraticable côté terrain (eau/roche restent bloquantes).
## `built` : true pour un naturel (arbre), false pour un chantier.
func place(kind: int, tile: int, map: SimMap, built: bool = false) -> Prop:
	var fp := PropDefs.footprint(kind)
	var fx := map.x_of(tile)
	var fy := map.y_of(tile)

	# Vérif préalable : on ne pose rien si une seule case refuse.
	for dy in fp.y:
		for dx in fp.x:
			var x := fx + dx
			var y := fy + dy
			if not map.in_bounds(x, y):
				return null
			if _by_tile.has(map.index(x, y)):
				return null
			if not map.is_terrain_walkable(x, y):
				return null

	var p := Prop.new()
	p.id = _next_id
	_next_id += 1
	p.kind = kind
	p.tile = tile
	p.built = built
	all.append(p)

	for dy in fp.y:
		for dx in fp.x:
			var x2 := fx + dx
			var y2 := fy + dy
			_by_tile[map.index(x2, y2)] = p
			if not PropDefs.walkable(kind):
				map.set_prop_blocked(x2, y2, true)
	return p


## Prop à la tuile donnée, ou null. Une tuile *intérieure* d'un footprint
## multi-tuiles renvoie bien le Prop (l'index couvre tout le footprint).
func at(tile: int) -> Prop:
	return _by_tile.get(tile)


func by_id(id: int) -> Prop:
	for p in all:
		if p.id == id:
			return p
	return null


## Retire par une tuile quelconque du footprint (résolue via _by_tile).
func remove(tile: int, map: SimMap) -> void:
	var p: Prop = _by_tile.get(tile)
	if p == null:
		return
	var fp := p.footprint()
	var fx := map.x_of(p.tile)
	var fy := map.y_of(p.tile)
	for dy in fp.y:
		for dx in fp.x:
			var x := fx + dx
			var y := fy + dy
			_by_tile.erase(map.index(x, y))
			if not PropDefs.walkable(p.kind):
				map.set_prop_blocked(x, y, false)
	all.erase(p)


## Prop fini, du bon type, libre, le plus proche à vol d'oiseau.
func nearest_free(kind: int, from_x: int, from_y: int, map: SimMap) -> Prop:
	var best: Prop = null
	var best_d := 1 << 30
	for p in all:
		if p.kind != kind or not p.is_free():
			continue
		var dx := map.x_of(p.tile) - from_x
		var dy := map.y_of(p.tile) - from_y
		var d := dx * dx + dy * dy
		if d < best_d:
			best_d = d
			best = p
	return best


func release(id: int) -> void:
	var p := by_id(id)
	if p != null:
		p.reserved_by = 0


func count_built(kind: int) -> int:
	var n := 0
	for p in all:
		if p.kind == kind and p.built:
			n += 1
	return n


## Nombre total (naturels + construits). Utile pour les tests.
func count(kind: int) -> int:
	var n := 0
	for p in all:
		if p.kind == kind:
			n += 1
	return n


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	var arr := []
	for p in all:
		arr.append(p.to_dict())
	return {"all": arr, "next": _next_id}


## Restaure les Props. Le caller (Sim) doit ensuite appeler
## rebuild_indexes(map) pour re-marquer blocked_by_prop et _by_tile.
static func from_dict(d: Dictionary) -> Props:
	var r := Props.new()
	r._next_id = int(d["next"])
	for pd in d["all"]:
		r.all.append(Prop.from_dict(pd))
	return r


## Repopule l'index inverse ET marque la carte comme "bloquée par un
## prop" partout où un Prop non-walkable est posé. Appelée après un load.
func rebuild_indexes(map: SimMap) -> void:
	_by_tile.clear()
	for p in all:
		var fp := p.footprint()
		var fx := map.x_of(p.tile)
		var fy := map.y_of(p.tile)
		for dy in fp.y:
			for dx in fp.x:
				var x := fx + dx
				var y := fy + dy
				_by_tile[map.index(x, y)] = p
				if not PropDefs.walkable(p.kind):
					map.set_prop_blocked(x, y, true)
