class_name Sim
extends RefCounted

## Le cœur du jeu. Données pures + tick(). Zéro Node, zéro appel au moteur
## de rendu, zéro delta en secondes : le seul temps qui existe ici, c'est
## le numéro de tick (C1, D3, D4).
##
## Toute l'architecture repose sur ça : sérialisation triviale, accéléré
## gratuit, sim hors-écran de la colonie abandonnée (3.5), tests headless.

const SAVE_VERSION := 7

## Les constantes de temps vivent dans Clock : les besoins en ont besoin
## sans avoir à connaître Sim.

## Nombre de pawns à la création d'une partie (Jalon 1).
const INITIAL_PAWNS := 5

## Cadence de re-décision d'un pawn au repos : il ne réévalue pas 10 fois
## par seconde. C'est le point d'accroche des buckets (C2) au Jalon 3.
const IDLE_RETRY_TICKS := 5

## Repousse des baies. Une tentative tous les REGROW_INTERVAL ticks, tant
## que la carte n'est pas saturée. Volontairement bête : c'est un
## régulateur pour que le proto tienne dans la durée, pas de l'écologie.
## La culture (lot 1c) le remplacera.
const REGROW_INTERVAL := 200
const BERRY_PER_TILES := 100

## Balayage rare : libère les jobs bloqués et poste les jobs manquants
## pour les ressources apparues (repousse, chargement d'ancienne save).
const BOARD_SWEEP_INTERVAL := 100

## Clefs du stock. Deux constantes, deux ressources : on est au proto (D13).
## Le jour où il y en a dix, elles vivront ailleurs.
const R_WOOD := "wood"
## Nourriture brute, telle que cueillie.
const R_FOOD := "food"
## Nourriture cuisinée. Rassasie deux fois mieux (cf. Action).
const R_MEAL := "meal"

## Au-delà de ce stock de repas, on arrête de cuisiner. Sans plafond, la
## colonie passerait sa vie aux fourneaux.
const MEAL_TARGET := 8

var world_seed: int = 0
var tick_count: int = 0
var map: SimMap = null

## RNG de la simulation. Son état est sauvegardé : recharger une partie
## rejoue exactement la même suite d'aléas.
var rng := RandomNumberGenerator.new()

var pawns: Array[Pawn] = []

## Stock global de la colonie. Volontairement plat : pas de coffres, pas
## de zones, pas d'objet Stockpile. La logistique spatiale est du Jalon 3.
var stock := {R_WOOD: 0, R_FOOD: 0, R_MEAL: 0}
var board := JobBoard.new()
var buildings := Buildings.new()

var _next_pawn_id: int = 1

## Cache, jamais sérialisé : il se reconstruit depuis la carte.
var pathfinder := Pathfinder.new()


func setup(p_seed: int, w: int, h: int) -> void:
	world_seed = p_seed
	# On ouvre la partie en milieu de matinée (~07:55). Démarrer à minuit
	# donnerait un écran noir et cinq dormeurs.
	tick_count = Clock.days(0.33)
	rng.seed = p_seed
	map = SimMap.new()
	map.resize(w, h)
	map.generate(p_seed)
	pawns.clear()
	_next_pawn_id = 1
	stock = {R_WOOD: 0, R_FOOD: 0, R_MEAL: 0}
	board = JobBoard.new()
	buildings = Buildings.new()
	# Poste les jobs de cueillette pour toutes les baies présentes à la
	# création. Les futures repousses seront postées à la volée.
	_post_forage_jobs_for_map()
	for _i in INITIAL_PAWNS:
		spawn_pawn()


## Un pas de simulation.
func tick() -> void:
	tick_count += 1
	_regrow()
	if tick_count % BOARD_SWEEP_INTERVAL == 0:
		board.sweep_stale(tick_count)
		sync_cook_jobs()
	for p in pawns:
		_tick_pawn(p)

## Avance de N ticks d'un coup. Fondement de l'accéléré, des tests,
## et de la sim hors-écran (3.5).
func advance(n: int) -> void:
	for _i in n:
		tick()

## Trois états mutuellement exclusifs, dans l'ordre de priorité : occupé
## sur place, en déplacement, disponible. Un pawn disponible ne redécide
## qu'un tick sur IDLE_RETRY_TICKS — et le décalage par `id` étale les
## décisions au lieu de les grouper. C'est le point d'accroche des
## buckets (C2) au Jalon 3.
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
		if map.tile_at(x, y) == Tiles.Type.GRASS and map.res_at(x, y) == Tiles.Res.NONE:
			map.set_res(x, y, Tiles.Res.BERRY)
			board.post(Job.Kind.FORAGE, map.index(x, y))
			return

## Utilisé au démarrage et après un chargement : synchronise la file avec
## l'état de la carte. `post` est idempotent, on peut le rappeler sans
## risque de doublon.
func _post_forage_jobs_for_map() -> void:
	for i in map.resources.size():
		if map.resources[i] == Tiles.Res.BERRY:
			board.post(Job.Kind.FORAGE, i)


## Aligne les jobs de cuisine sur l'état du stock. Un feu de camp n'est
## pas une ressource qui disparaît : son job va et vient au gré des
## réserves, il n'est donc ni posté à la construction ni retiré à l'usage,
## mais recalculé périodiquement.
##
## Public : appelée par le balayage ET à la fin d'une construction, pour
## qu'un feu tout neuf se mette au travail sans attendre le prochain
## balayage.
func sync_cook_jobs() -> void:
	var wanted := int(stock.get(R_MEAL, 0)) < MEAL_TARGET \
		and int(stock.get(R_FOOD, 0)) >= ResourceDefs.COOK_RAW
	for b in buildings.all:
		if b.kind != Building.Kind.CAMPFIRE or not b.built:
			continue
		var j := board.find(Job.Kind.COOK, b.tile)
		if wanted and j == null:
			board.post(Job.Kind.COOK, b.tile)
		elif not wanted and j != null and j.is_free():
			board.complete(j.id)
			

## Le joueur désigne une tuile. Si elle contient une ressource récoltable
## qui n'a pas encore de job, on en poste un. Idempotent.
func designate(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	var i := map.index(x, y)
	if map.designations[i] != 0:
		return
	map.designations[i] = 1

	var res := map.res_at(x, y)
	if res == Tiles.Res.TREE:
		board.post(Job.Kind.CHOP, i)
	elif res == Tiles.Res.BERRY:
		board.post(Job.Kind.FORAGE, i)


## Annule la désignation. Le job reste en file s'il n'a pas encore été
## réclamé — on le laisse finir si un pawn est déjà en route.
func undesignate(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	map.designations[map.index(x, y)] = 0

## Pose un chantier et poste le job de construction correspondant.
## Le bois n'est pas prélevé ici : il le sera au moment où un pawn se met
## réellement au travail. Poser un plan ne coûte rien.
func place_blueprint(kind: int, x: int, y: int) -> bool:
	if not map.in_bounds(x, y):
		return false
	var i := map.index(x, y)
	var b := buildings.place(kind, i, map)
	if b == null:
		return false
	board.post(Job.Kind.BUILD, i)
	return true


## Annule un chantier. Un chantier déjà réservé par un pawn est laissé
## tranquille : il finira. Un bâtiment terminé se démolit (le bois est
## perdu — pas de récupération au proto).
func remove_blueprint(x: int, y: int) -> void:
	if not map.in_bounds(x, y):
		return
	var i := map.index(x, y)
	var b := buildings.at(i)
	if b == null:
		return
	if not b.built:
		var j := board.find(Job.Kind.BUILD, i)
		if j != null:
			if not j.is_free():
				return
			board.complete(j.id)
	buildings.remove(i)

# --- Pawns -------------------------------------------------------------

func spawn_pawn() -> Pawn:
	var p := Pawn.new()
	p.id = _next_pawn_id
	_next_pawn_id += 1
	var t := _random_walkable_tile()
	p.x = map.x_of(t)
	p.y = map.y_of(t)
	# Des besoins échelonnés à la naissance : sinon des pawns créés au même
	# tick avec les mêmes pentes mangent et dorment en choeur pour toujours.
	for k in Needs.COUNT:
		p.needs.set_value(k, rng.randf_range(0.45, 1.0), tick_count)
	pawns.append(p)
	return p


## Tirage aléatoire d'abord (quasi toujours suffisant), balayage exhaustif
## en secours (carte très fermée). Utilise le RNG de la sim : le tirage
## fait donc partie de l'état sauvegardé.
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


# --- Temps dérivé (aucun état stocké) ----------------------------------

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
		"buildings": buildings.to_dict(),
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
	s.buildings = Buildings.from_dict(d["buildings"])
	for pd in d["pawns"]:
		s.pawns.append(Pawn.from_dict(pd))
	return s


func save_to_file(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	# full_objects = false : on ne stocke que des types natifs.
	# Charger une sauvegarde ne peut donc jamais instancier d'objet arbitraire.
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


## Empreinte de l'état complet. Deux sims de même empreinte sont
## indiscernables. C'est l'outil de vérification du Jalon 0 et le filet
## de sécurité de tout ce qui viendra après (déterminisme, save/load).
func checksum() -> int:
	return hash(var_to_bytes(to_dict()))
