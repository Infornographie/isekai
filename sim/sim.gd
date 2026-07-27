class_name Sim
extends RefCounted

## Le cœur du jeu. Données pures + tick(). Zéro Node, zéro appel au moteur
## de rendu, zéro delta en secondes : le seul temps qui existe ici, c'est
## le numéro de tick (C1, D3, D4).
##
## Toute l'architecture repose sur ça : sérialisation triviale, accéléré
## gratuit, sim hors-écran de la colonie abandonnée (3.5), tests headless.

const SAVE_VERSION := 2

## Fréquence de simulation. Le framerate n'a aucune influence dessus.
const TICKS_PER_SECOND := 10

## Une journée de jeu = 4 minutes réelles à vitesse x1.
## À x10, une journée passe en 24 secondes.
const TICKS_PER_DAY := TICKS_PER_SECOND * 60 * 4

## Nombre de pawns à la création d'une partie (Jalon 1).
const INITIAL_PAWNS := 5

## Cadence de re-décision d'un pawn au repos : il ne réévalue pas 10 fois
## par seconde. C'est le point d'accroche des buckets (C2) au Jalon 3.
const IDLE_RETRY_TICKS := 5

var world_seed: int = 0
var tick_count: int = 0
var map: SimMap = null

## RNG de la simulation. Son état est sauvegardé : recharger une partie
## rejoue exactement la même suite d'aléas.
var rng := RandomNumberGenerator.new()

var pawns: Array[Pawn] = []
var _next_pawn_id: int = 1

## Cache, jamais sérialisé : il se reconstruit depuis la carte.
var pathfinder := Pathfinder.new()


func setup(p_seed: int, w: int, h: int) -> void:
	world_seed = p_seed
	tick_count = 0
	rng.seed = p_seed
	map = SimMap.new()
	map.resize(w, h)
	map.generate(p_seed)
	pawns.clear()
	_next_pawn_id = 1
	for _i in INITIAL_PAWNS:
		spawn_pawn()


## Un pas de simulation.
## Lot 1b : besoins paresseux et scoring d'actions remplaceront _wander().
func tick() -> void:
	tick_count += 1
	for p in pawns:
		if not p.is_moving() and (tick_count + p.id) % IDLE_RETRY_TICKS == 0:
			_wander(p)
		p.step_movement(map)


## Avancer de plusieurs ticks d'un coup (accéléré, rattrapage, sim abstraite).
func advance(n: int) -> void:
	for _i in n:
		tick()


# --- Pawns -------------------------------------------------------------

func spawn_pawn() -> Pawn:
	var p := Pawn.new()
	p.id = _next_pawn_id
	_next_pawn_id += 1
	var t := _random_walkable_tile()
	p.x = map.x_of(t)
	p.y = map.y_of(t)
	pawns.append(p)
	return p


## ÉCHAFAUDAGE (lot 1a) : faute d'IA, un pawn au repos part vers une tuile
## marchable au hasard. Il n'existe que pour prouver que le déplacement
## fonctionne. À SUPPRIMER au lot 1b, remplacé par le scoring d'actions.
func _wander(p: Pawn) -> void:
	var t := _random_walkable_tile()
	p.follow(pathfinder.find_path(map, p.x, p.y, map.x_of(t), map.y_of(t)))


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
	# Division entière volontaire : on veut le numéro de jour, pas une fraction.
	@warning_ignore("integer_division")
	return tick_count / TICKS_PER_DAY


func day_fraction() -> float:
	return float(tick_count % TICKS_PER_DAY) / float(TICKS_PER_DAY)


func clock_string() -> String:
	var minutes := int(day_fraction() * 1440.0)
	@warning_ignore("integer_division")
	return "%02d:%02d" % [minutes / 60, minutes % 60]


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
