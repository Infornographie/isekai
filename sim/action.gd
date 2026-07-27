class_name Action
extends RefCounted

## Le catalogue d'actions : ce qu'un pawn peut faire, ce que ça vaut, et
## ce que ça produit.
##
## Scoring et exécution vivent ensemble : c'est la même logique vue à deux
## instants. Les séparer obligerait à décrire chaque action à deux endroits.
##
## Cette couche ne reçoit QUE ce qu'elle manipule — carte, pathfinder, rng,
## tick — et jamais l'objet Sim. Sans ça, `sim.gd` et `action.gd` se
## référenceraient mutuellement.

enum Kind {
	NONE = 0,
	STROLL = 1,
	EAT = 2,
	SLEEP = 3,
	FORAGE = 4,
	CHOP = 5,
	BUILD = 6,
}

## Score plancher de la flânerie. C'est LUI, le seuil de déclenchement des
## autres actions : un besoin ne mobilise le pawn que lorsqu'il vaut plus
## cher que de ne rien faire. Aucun seuil magique à régler ailleurs.
const STROLL_SCORE := 0.05
const STROLL_RADIUS := 8

const EAT_TICKS := 60
const FORAGE_TICKS := 30
const CHOP_TICKS := 80

## Un lit divise la durée du sommeil par ce facteur. C'est la première
## récompense visible d'une construction : la colonie passe moins de
## temps couchée, donc plus de temps à travailler.
const BED_SPEED := 2.0

## Seuil de déclenchement de la cueillette : sous ce nombre de rations, la
## colonie envoie quelqu'un chercher à manger. C'est un besoin *collectif*,
## pas individuel — d'où le seuil sur le stock et non sur un pawn.
const FORAGE_STOCK_THRESHOLD := 8


## Durée d'un sommeil complet (0 -> 1), en jours de jeu.
const SLEEP_DAYS := 0.35


## Choisit une action et l'engage. Seul point d'entrée depuis Sim.
##
## INVARIANT : aucune action ne peut immobiliser un pawn. On descend le
## classement jusqu'à ce qu'une démarre — une cible inatteignable ou
## disparue fait passer à la suivante, jamais figer sur place.
static func decide(p: Pawn, sim: Sim) -> void:
	_release_job(p, sim)
	_release_bed(p, sim)
	p.abandon()
	p.needs.normalize(sim.tick_count)

	for kind in _ranked(p, sim):
		if _begin(p, kind, sim):
			return
	_release_job(p, sim)
	_release_bed(p, sim)
	p.abandon()


## Rend un éventuel job à la file. Sans opération si le pawn n'en tenait
## pas. Centralise la gestion pour que `abandon()` reste ignorant de Sim.
static func _release_job(p: Pawn, sim: Sim) -> void:
	if p.job_id != 0:
		sim.board.release(p.job_id)
		p.job_id = 0

## Rend un lit réservé. Symétrique de _release_job.
static func _release_bed(p: Pawn, sim: Sim) -> void:
	if p.bed_id != 0:
		sim.buildings.release(p.bed_id)
		p.bed_id = 0

## Candidates par score décroissant. La flânerie y figure avec son score
## plancher : elle est le repli naturel sans être un cas particulier.
## Un score nul sort de la liste — un pawn rassasié ne "tente" pas de manger.
static func _ranked(p: Pawn, sim: Sim) -> Array:
	var scored := [
		[_score(p, Kind.EAT, sim), Kind.EAT],
		[_score(p, Kind.SLEEP, sim), Kind.SLEEP],
		[_score(p, Kind.FORAGE, sim), Kind.FORAGE],
		[_score(p, Kind.BUILD, sim), Kind.BUILD],
		[_score(p, Kind.CHOP, sim), Kind.CHOP],
		[STROLL_SCORE, Kind.STROLL],
	]
	scored.sort_custom(func(a, b): return a[0] > b[0])

	var out := []
	for e in scored:
		if e[0] > 0.0:
			out.append(e[1])
	return out
	

## Le pawn vient d'atteindre sa cible. Le monde a pu changer pendant le
## trajet : on revérifie toujours avant d'agir.
static func arrive(p: Pawn, sim: Sim) -> void:
	var tx := sim.map.x_of(p.target)
	var ty := sim.map.y_of(p.target)
	match p.intent:
		Kind.FORAGE:
			if sim.map.res_at(tx, ty) != Tiles.Res.BERRY:
				_release_job(p, sim)
				p.abandon()
				return
			sim.map.set_res(tx, ty, Tiles.Res.NONE)
			sim.stock[Sim.R_FOOD] = int(sim.stock.get(Sim.R_FOOD, 0)) + 1
			sim.board.complete(p.job_id)
			p.job_id = 0
			p.busy_ticks = FORAGE_TICKS
		Kind.CHOP:
			if sim.map.res_at(tx, ty) != Tiles.Res.TREE:
				_release_job(p, sim)
				p.abandon()
				return
			sim.map.set_res(tx, ty, Tiles.Res.NONE)
			sim.board.complete(p.job_id)
			p.job_id = 0
			p.busy_ticks = CHOP_TICKS
		Kind.BUILD:
			var b := sim.buildings.at(p.target)
			# Le monde a pu bouger : chantier annulé, ou bois consommé par
			# un autre chantier pendant le trajet.
			if b == null or b.built or int(sim.stock.get(Sim.R_WOOD, 0)) < b.cost():
				_release_job(p, sim)
				p.abandon()
				return
			sim.stock[Sim.R_WOOD] = int(sim.stock[Sim.R_WOOD]) - b.cost()
			sim.board.complete(p.job_id)
			p.job_id = 0
			p.busy_ticks = b.work_ticks()
		Kind.SLEEP:
			# Arrivé au lit réservé.
			_start_sleep(p, sim.tick_count, true)
		_:
			p.abandon()


## Fin de la phase sur place.
static func complete(p: Pawn, sim: Sim) -> void:
	var tick := sim.tick_count
	match p.intent:
		Kind.EAT:
			if int(sim.stock.get(Sim.R_FOOD, 0)) > 0:
				sim.stock[Sim.R_FOOD] = int(sim.stock[Sim.R_FOOD]) - 1
				p.needs.set_value(Needs.Kind.FOOD, 1.0, tick)
		Kind.SLEEP:
			p.needs.set_value(Needs.Kind.REST, 1.0, tick)
			_release_bed(p, sim)
		Kind.CHOP:
			sim.stock[Sim.R_WOOD] = int(sim.stock.get(Sim.R_WOOD, 0)) + 1
		Kind.BUILD:
			# Le bois a été prélevé au début du chantier : ici, on livre.
			var b := sim.buildings.at(p.target)
			if b != null:
				b.built = true
	p.abandon()


# --- Scoring -----------------------------------------------------------

static func _score(p: Pawn, kind: int, sim: Sim) -> float:
	var tick := sim.tick_count
	match kind:
		Kind.EAT:
			if int(sim.stock.get(Sim.R_FOOD, 0)) <= 0:
				return 0.0
			return _urgency(p.needs.value(Needs.Kind.FOOD, tick))
		Kind.SLEEP:
			return _urgency(p.needs.value(Needs.Kind.REST, tick))
		Kind.FORAGE:
			if int(sim.stock.get(Sim.R_FOOD, 0)) >= FORAGE_STOCK_THRESHOLD:
				return 0.0
			return 0.35
		Kind.CHOP:
			# Score constant modéré, comme FORAGE. Pas de seuil sur le
			# stock de bois : le joueur a désigné, on obéit.
			return 0.30
		Kind.BUILD:
			# Construire passe devant couper (0.30) : le bois qui dort au
			# stock ne sert à rien. Reste derrière cueillir (0.35) : on ne
			# bâtit pas le ventre vide.
			return 0.32
	return 0.0


## Courbe d'urgence : plate tant que ça va, verticale quand ça urge.
## Le carré suffit — une courbe plus savante ne se verrait pas à l'écran.
static func _urgency(v: float) -> float:
	var lack := 1.0 - v
	return lack * lack


# --- Engagement --------------------------------------------------------

static func _begin(p: Pawn, kind: int, sim: Sim) -> bool:
	p.intent = kind
	match kind:
		Kind.SLEEP:
			# Un lit libre, sinon on dort par terre comme avant.
			var bed := sim.buildings.nearest_free(Building.Kind.BED, p.x, p.y, sim.map)
			if bed != null:
				bed.reserved_by = p.id
				p.bed_id = bed.id
				if _walk_to(p, bed.tile, sim):
					return true
				_release_bed(p, sim)
			p.target = sim.map.index(p.x, p.y)
			_start_sleep(p, sim.tick_count, false)
			return true
		Kind.EAT:
			p.target = sim.map.index(p.x, p.y)
			_start_eat(p, sim.tick_count)
			return true
		Kind.FORAGE:
			var j := sim.board.claim(p.id, Job.Kind.FORAGE, p.x, p.y,
					sim.map, sim.tick_count)
			if j == null:
				return false
			p.job_id = j.id
			return _walk_to(p, j.target, sim)
		Kind.CHOP:
			var j := sim.board.claim(p.id, Job.Kind.CHOP, p.x, p.y,
					sim.map, sim.tick_count)
			if j == null:
				return false
			p.job_id = j.id
			return _walk_to(p, j.target, sim)
		Kind.BUILD:
			var j := sim.board.claim(p.id, Job.Kind.BUILD, p.x, p.y,
					sim.map, sim.tick_count)
			if j == null:
				return false
			# Vérification des moyens AVANT de partir : un pawn ne
			# traverse pas la carte pour découvrir qu'il manque du bois.
			var b := sim.buildings.at(j.target)
			if b == null or b.built or int(sim.stock.get(Sim.R_WOOD, 0)) < b.cost():
				sim.board.release(j.id)
				return false
			p.job_id = j.id
			return _walk_to(p, j.target, sim)
		Kind.STROLL:
			var t := _stroll_target(p, sim.map, sim.rng)
			return t >= 0 and _walk_to(p, t, sim)
	return false


static func _walk_to(p: Pawn, t: int, sim: Sim) -> bool:
	p.target = t
	var tx := sim.map.x_of(t)
	var ty := sim.map.y_of(t)

	# Si la cible elle-même est marchable, on y va directement.
	if sim.map.is_walkable(tx, ty):
		if sim.map.index(p.x, p.y) == t:
			arrive(p, sim)
			return p.busy_ticks > 0 or p.intent == Kind.NONE
		var path := sim.pathfinder.find_path(sim.map, p.x, p.y, tx, ty)
		if path.is_empty():
			_release_job(p, sim)
			return false
		p.follow(path)
		return true

	# La cible est un obstacle (arbre). On vise le voisin marchable le
	# plus proche du pawn. Si aucun n'existe, le job est inatteignable.
	var best := -1
	var best_d := 1 << 30
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			var nx := tx + dx
			var ny := ty + dy
			if sim.map.is_walkable(nx, ny):
				var ddx := nx - p.x
				var ddy := ny - p.y
				var d := ddx * ddx + ddy * ddy
				if d < best_d:
					best_d = d
					best = sim.map.index(nx, ny)
	if best < 0:
		_release_job(p, sim)
		return false

	if sim.map.index(p.x, p.y) == best:
		arrive(p, sim)
		return p.busy_ticks > 0 or p.intent == Kind.NONE

	var path := sim.pathfinder.find_path(sim.map, p.x, p.y,
			sim.map.x_of(best), sim.map.y_of(best))
	if path.is_empty():
		_release_job(p, sim)
		return false
	p.follow(path)
	return true


static func _stroll_target(p: Pawn, map: SimMap, rng: RandomNumberGenerator) -> int:
	for _attempt in 16:
		var x := p.x + rng.randi_range(-STROLL_RADIUS, STROLL_RADIUS)
		var y := p.y + rng.randi_range(-STROLL_RADIUS, STROLL_RADIUS)
		if map.is_walkable(x, y):
			return map.index(x, y)
	return -1


## Manger consomme une ration au terme des EAT_TICKS. La pente sert juste
## à ce que la barre remonte visuellement pendant l'action.
static func _start_eat(p: Pawn, tick: int) -> void:
	var v := p.needs.value(Needs.Kind.FOOD, tick)
	p.needs.set_rate(Needs.Kind.FOOD, (1.0 - v) / float(EAT_TICKS), tick)
	p.busy_ticks = EAT_TICKS


## Dormir : la pente est fixe, la durée s'adapte. Un pawn à moitié reposé
## dort deux fois moins longtemps — et un lit divise encore par BED_SPEED.
static func _start_sleep(p: Pawn, tick: int, in_bed: bool) -> void:
	var v := p.needs.value(Needs.Kind.REST, tick)
	var full := float(Clock.days(SLEEP_DAYS))
	if in_bed:
		full /= BED_SPEED
	p.needs.set_rate(Needs.Kind.REST, 1.0 / full, tick)
	p.busy_ticks = maxi(1, int((1.0 - v) * full))
