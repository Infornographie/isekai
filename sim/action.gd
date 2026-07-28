class_name Action
extends RefCounted

## Dispatcher d'actions. Chaque action vit dans sim/actions/.
## Ici : l'enum, le classement, le dispatch, et les utilitaires partagés.

enum Kind {
	NONE = 0,
	STROLL = 1,
	EAT = 2,
	SLEEP = 3,
	FORAGE = 4,
	CHOP = 5,
	BUILD = 6,
	COOK = 7,
}

const STROLL_SCORE := 0.05
const STROLL_RADIUS := 8


## Choisit une action et l'engage. Seul point d'entrée depuis Sim.
##
## INVARIANT : aucune action ne peut immobiliser un pawn. On descend le
## classement jusqu'à ce qu'une démarre — une cible inatteignable ou
## disparue fait passer à la suivante, jamais figer sur place.
static func decide(p: Pawn, sim: Sim) -> void:
	release_job(p, sim)
	release_bed(p, sim)
	p.abandon()
	p.needs.normalize(sim.tick_count)

	for kind in _ranked(p, sim):
		if _begin(p, kind, sim):
			return
	release_job(p, sim)
	release_bed(p, sim)
	p.abandon()


## Le pawn vient d'atteindre sa cible. Dispatch vers le module concerné.
## Si le module renvoie false, le pawn abandonne proprement.
static func arrive(p: Pawn, sim: Sim) -> void:
	var ok := false
	match p.intent:
		Kind.FORAGE: ok = ActForage.arrive(p, sim)
		Kind.CHOP:   ok = ActChop.arrive(p, sim)
		Kind.BUILD:  ok = ActBuild.arrive(p, sim)
		Kind.COOK:   ok = ActCook.arrive(p, sim)
		Kind.SLEEP:  ok = ActSleep.arrive(p, sim)
	if not ok:
		release_job(p, sim)
		p.abandon()


## Fin de la phase sur place. Le module fait son effet, puis on abandonne.
static func complete(p: Pawn, sim: Sim) -> void:
	match p.intent:
		Kind.EAT:    ActEat.complete(p, sim)
		Kind.SLEEP:  ActSleep.complete(p, sim)
		Kind.CHOP:   ActChop.complete(p, sim)
		Kind.COOK:   ActCook.complete(p, sim)
		Kind.BUILD:  ActBuild.complete(p, sim)
	p.abandon()


# --- Utilitaires partagés -----------------------------------------------

## Rend un éventuel job à la file. Idempotent.
static func release_job(p: Pawn, sim: Sim) -> void:
	if p.job_id != 0:
		sim.board.release(p.job_id)
		p.job_id = 0


## Rend un lit réservé. Idempotent.
static func release_bed(p: Pawn, sim: Sim) -> void:
	if p.bed_id != 0:
		sim.buildings.release(p.bed_id)
		p.bed_id = 0


## Courbe d'urgence : plate tant que ça va, verticale quand ça urge.
static func urgency(v: float) -> float:
	var lack := 1.0 - v
	return lack * lack


## Déplace un pawn vers une tuile. Gère le cas « déjà sur place » (appelle
## arrive) et le cas « cible obstacle » (vise le voisin le plus proche).
## Renvoie false si la cible est inatteignable.
static func walk_to(p: Pawn, t: int, sim: Sim) -> bool:
	p.target = t
	var tx := sim.map.x_of(t)
	var ty := sim.map.y_of(t)

	if sim.map.is_walkable(tx, ty):
		if sim.map.index(p.x, p.y) == t:
			arrive(p, sim)
			return p.busy_ticks > 0 or p.intent == Kind.NONE
		var path := sim.pathfinder.find_path(sim.map, p.x, p.y, tx, ty)
		if path.is_empty():
			release_job(p, sim)
			return false
		p.follow(path)
		return true

	# La cible est un obstacle (arbre). On vise le voisin marchable le
	# plus proche du pawn.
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
		release_job(p, sim)
		return false

	if sim.map.index(p.x, p.y) == best:
		arrive(p, sim)
		return p.busy_ticks > 0 or p.intent == Kind.NONE

	var path := sim.pathfinder.find_path(sim.map, p.x, p.y,
			sim.map.x_of(best), sim.map.y_of(best))
	if path.is_empty():
		release_job(p, sim)
		return false
	p.follow(path)
	return true


# --- Scoring (privé) ----------------------------------------------------

static func _ranked(p: Pawn, sim: Sim) -> Array:
	var scored := [
		[_score(p, Kind.EAT, sim),    Kind.EAT],
		[_score(p, Kind.SLEEP, sim),  Kind.SLEEP],
		[_score(p, Kind.FORAGE, sim), Kind.FORAGE],
		[_score(p, Kind.COOK, sim),   Kind.COOK],
		[_score(p, Kind.BUILD, sim),  Kind.BUILD],
		[_score(p, Kind.CHOP, sim),   Kind.CHOP],
		[STROLL_SCORE,                Kind.STROLL],
	]
	scored.sort_custom(func(a, b): return a[0] > b[0])

	var out := []
	for e in scored:
		if e[0] > 0.0:
			out.append(e[1])
	return out


static func _score(p: Pawn, kind: int, sim: Sim) -> float:
	match kind:
		Kind.EAT:    return ActEat.score(p, sim)
		Kind.SLEEP:  return ActSleep.score(p, sim)
		Kind.FORAGE: return ActForage.score(p, sim)
		Kind.COOK:   return ActCook.score(p, sim)
		Kind.BUILD:  return ActBuild.score(p, sim)
		Kind.CHOP:   return ActChop.score(p, sim)
	return 0.0


static func _begin(p: Pawn, kind: int, sim: Sim) -> bool:
	p.intent = kind
	match kind:
		Kind.EAT:    return ActEat.begin(p, sim)
		Kind.SLEEP:  return ActSleep.begin(p, sim)
		Kind.FORAGE: return ActForage.begin(p, sim)
		Kind.CHOP:   return ActChop.begin(p, sim)
		Kind.BUILD:  return ActBuild.begin(p, sim)
		Kind.COOK:   return ActCook.begin(p, sim)
		Kind.STROLL:
			var t := _stroll_target(p, sim.map, sim.rng)
			return t >= 0 and walk_to(p, t, sim)
	return false


static func _stroll_target(p: Pawn, map: SimMap, rng: RandomNumberGenerator) -> int:
	for _attempt in 16:
		var x := p.x + rng.randi_range(-STROLL_RADIUS, STROLL_RADIUS)
		var y := p.y + rng.randi_range(-STROLL_RADIUS, STROLL_RADIUS)
		if map.is_walkable(x, y):
			return map.index(x, y)
	return -1
