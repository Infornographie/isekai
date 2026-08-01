class_name Sim
extends RefCounted

## Le cœur du jeu. Données pures + tick(). Zéro Node, zéro appel au moteur
## de rendu, zéro delta en secondes : le seul temps qui existe ici, c'est
## le numéro de tick (C1, D3, D4).

const SAVE_VERSION := 8

const INITIAL_PAWNS := 5
const IDLE_RETRY_TICKS := 5
const REGROW_INTERVAL := 200
const BERRY_PER_TILES := 100
const BOARD_SWEEP_INTERVAL := 100

const R_WOOD := "wood"
const R_FOOD := "food"
const R_MEAL := "meal"
const MEAL_TARGET := 8

## Bruit pour la forêt : mêmes fréquences qu'avant la migration.
const FOREST_FREQ := 0.09
const FOREST_THRESHOLD := 0.15
const FOREST_DENSITY := 0.55

var world_seed: int = 0
var tick_count: int = 0
var map: SimMap = null
var rng := RandomNumberGenerator.new()
var pawns: Array[Pawn] = []
var stock := {R_WOOD: 0, R_FOOD: 0, R_MEAL: 0}
var board := JobBoard.new()
var props := Props.new()

var _next_pawn_id: int = 1

var pathfinder := Pathfinder.new()


func setup(p_seed: int, w: int, h: int) -> void:
	world_seed = p_seed
	tick_count = Clock.days(0.33)
	rng.seed = p_seed
	map = SimMap.new()
	map.resize(w, h)
	map.generate(p_seed)
	pawns.clear()
	_next_pawn_id = 1
	stock = {R_WOOD: 0, R_FOOD: 0, R_MEAL: 0}
	board = JobBoard.new()
	props = Props.new()
	_generate_trees()
	_post_forage_jobs_for_map()
	for _i in INITIAL_PAWNS:
		spawn_pawn()


## Pose les Props arbres. Utilise un RNG dédié (world_seed+2024) pour ne
## pas interférer avec `rng` (l'aléa de gameplay).
func _generate_trees() -> void:
	var forest := FastNoiseLite.new()
	forest.seed = world_seed + 1337
	forest.noise_type = FastNoiseLite.TYPE_PERLIN
	forest.frequency = FOREST_FREQ

	var tree_rng := RandomNumberGenerator.new()
	tree_rng.seed = world_seed + 2024

	for y in map.height:
		for x in map.width:
			if map.tile_at(x, y) != Tiles.Type.GRASS:
				continue
			if map.res_at(x, y) != Tiles.Res.NONE:
				continue  # pas d'arbre sur une baie
			if forest.get_noise_2d(float(x), float(y)) > FOREST_THRESHOLD \
				and tree_rng.randf() < FOREST_DENSITY:
				props.place(Prop.Kind.TREE, map.index(x, y), map, true)


func tick() -> void:
	tick_count += 1
	_regrow()
	if tick_count % BOARD_SWEEP_INTERVAL == 0:
		board.sweep_stale(tick_count)
		sync_cook_jobs()
	for p in pawns:
		_tick_pawn(p)


func advance(n: int) -> void:
	for _i in n:
		tick()


func _tick_pawn(p: Pawn) -> void:
	if p.busy_ticks > 0:
		p.busy_ticks -= 1
		if p.busy_ticks == 0:
			Action.complete(p, self)
		return

	if p.is_moving():
		if p.step_movement(map) and not p.is_moving():
			Action.arrive(p, self)
		return

	if (tick_count + p.id) % IDLE_RETRY_TICKS == 0:
		Action.decide(p, self)


func _regrow() -> void:
	if tick_count % REGROW_INTERVAL != 0:
		return
	@warning_ignore("integer_division")
	var cap := map.tiles.size() / BERRY_PER_TILES
	if map.count_res(Tiles.Res.BERRY) >= cap:
		return
	for _attempt in 32:
		var x := rng.randi_range(0, map.width - 1)
		var y := rng.randi_range(0, map.height - 1)
		if map.tile_at(x, y) == Tiles.Type.GRASS \
			and map.res_at(x, y) == Tiles.Res.NONE \
			and props.at(map.index(x, y)) == null:
			map.set_res(x, y, Tiles.Res.BERRY)
			board.post(Job.Kind.FORAGE, map.index(x, y))
			return


func _post_forage_jobs_for_map() -> void:
	for i in map.resources.size():
		if map.resources[i] == Tiles.Res.BERRY:
			board.post(Job.Kind.FORAGE, i)


## Aligne les jobs de cuisine sur l'état du stock.
func sync_cook_jobs() -> void:
	var wanted := int(stock.get(R_MEAL, 0)) < MEAL_TARGET \
		and int(stock.get(R_FOOD, 0)) >= ResourceDefs.COOK_RAW
	for b in props.all:
		if b.kind != Prop.Kind.CAMPFIRE or not b.built:
			continue
		var j := board.find(Job.Kind.COOK, b.tile)
		if wanted and j == null:
			board.post(Job.Kind.COOK, b.tile)
		elif not wanted and j != null and j.is_free():
			board.complete(j.id)


## Désignation d'une tuile. Un arbre → CHOP visant l'ancre du Prop, une
## baie → FORAGE sur la tuile. Idempotent.
func designate(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	var i := map.index(x, y)
	if map.designations[i] != 0:
		return
	map.designations[i] = 1

	var prop := props.at(i)
	if prop != null and prop.kind == Prop.Kind.TREE:
		board.post(Job.Kind.CHOP, prop.tile)
		return
	if map.res_at(x, y) == Tiles.Res.BERRY:
		board.post(Job.Kind.FORAGE, i)


func undesignate(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	map.designations[map.index(x, y)] = 0


## Pose un chantier (built=false). Le bois sera prélevé à l'arrivée du
## constructeur (D31).
func place_blueprint(kind: int, x: int, y: int) -> bool:
	if not map.in_bounds(x, y):
		return false
	var i := map.index(x, y)
	var p := props.place(kind, i, map, false)
	if p == null:
		return false
	board.post(Job.Kind.BUILD, i)
	return true


func remove_blueprint(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	var i := map.index(x, y)
	var p := props.at(i)
	if p == null:
		return
	if not p.built:
		var j := board.find(Job.Kind.BUILD, p.tile)
		if j != null:
			if not j.is_free():
				return
			board.complete(j.id)
	props.remove(p.tile, map)


# --- Pawns -------------------------------------------------------------

func spawn_pawn() -> Pawn:
	var p := Pawn.new()
	p.id = _next_pawn_id
	_next_pawn_id += 1
	var t := _random_walkable_tile()
	p.x = map.x_of(t)
	p.y = map.y_of(t)
	for k in Needs.COUNT:
		p.needs.set_value(k, rng.randf_range(0.45, 1.0), tick_count)
	pawns.append(p)
	return p


func _random_walkable_tile() -> int:
	for _attempt in 64:
		var x := rng.randi_range(0, map.width - 1)
		var y := rng.randi_range(0, map.height - 1)
		if map.is_walkable(x, y):
			return map.index(x, y)
	for i in map.tiles.size():
		if map.is_walkable(map.x_of(i), map.y_of(i)):
			return i
	push_error("Aucune tuile marchable sur la carte.")
	return 0


# --- Temps dérivé ------------------------------------------------------

func day() -> int:
	return Clock.day_of(tick_count)


func day_fraction() -> float:
	return Clock.fraction_of(tick_count)


func clock_string() -> String:
	return Clock.string_of(tick_count)


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	var ps := []
	for p in pawns:
		ps.append(p.to_dict())
	return {
		"version": SAVE_VERSION,
		"seed": world_seed,
		"tick": tick_count,
		"rng_seed": rng.seed,
		"rng_state": rng.state,
		"map": map.to_dict(),
		"pawns": ps,
		"next_id": _next_pawn_id,
		"stock": stock,
		"board": board.to_dict(),
		"props": props.to_dict(),
	}


static func from_dict(d: Dictionary) -> Sim:
	if int(d.get("version", -1)) != SAVE_VERSION:
		push_error("Sauvegarde de version incompatible (attendu %d)." % SAVE_VERSION)
		return null
	var s := Sim.new()
	s.world_seed = int(d["seed"])
	s.tick_count = int(d["tick"])
	s.rng.seed = int(d["rng_seed"])
	s.rng.state = int(d["rng_state"])
	s.map = SimMap.from_dict(d["map"])
	s._next_pawn_id = int(d["next_id"])
	s.stock = d["stock"]
	s.board = JobBoard.from_dict(d["board"])
	s.props = Props.from_dict(d["props"])
	s.props.rebuild_indexes(s.map)
	for pd in d["pawns"]:
		s.pawns.append(Pawn.from_dict(pd))
	return s


func save_to_file(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_var(to_dict(), false)
	f.close()
	return OK


static func load_from_file(path: String) -> Sim:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var d: Variant = f.get_var(false)
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Fichier de sauvegarde illisible : %s" % path)
		return null
	return from_dict(d)


func checksum() -> int:
	return hash(var_to_bytes(to_dict()))
