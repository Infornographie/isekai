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
}

## Score plancher de la flânerie. C'est LUI, le seuil de déclenchement des
## autres actions : un besoin ne mobilise le pawn que lorsqu'il vaut plus
## cher que de ne rien faire. Aucun seuil magique à régler ailleurs.
const STROLL_SCORE := 0.05
const STROLL_RADIUS := 8

const EAT_TICKS := 60
## Durée d'un sommeil complet (0 -> 1), en jours de jeu.
const SLEEP_DAYS := 0.35


## Choisit une action et l'engage. Seul point d'entrée depuis Sim.
##
## INVARIANT : aucune action ne peut immobiliser un pawn. On descend le
## classement jusqu'à ce qu'une démarre — une cible inatteignable ou
## disparue fait passer à la suivante, jamais figer sur place.
static func decide(p: Pawn, map: SimMap, pathfinder: Pathfinder,
		rng: RandomNumberGenerator, tick: int) -> void:
	p.abandon()
	p.needs.normalize(tick)

	for kind in _ranked(p, tick):
		if _begin(p, kind, map, pathfinder, rng, tick):
			return
	p.abandon()


## Candidates par score décroissant. La flânerie y figure avec son score
## plancher : elle est le repli naturel sans être un cas particulier.
## Un score nul sort de la liste — un pawn rassasié ne "tente" pas de manger.
static func _ranked(p: Pawn, tick: int) -> Array:
	var scored := [
		[_score(p, Kind.EAT, tick), Kind.EAT],
		[_score(p, Kind.SLEEP, tick), Kind.SLEEP],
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
static func arrive(p: Pawn, map: SimMap, tick: int) -> void:
	if p.intent == Kind.EAT:
		if map.res_at(p.x, p.y) != Tiles.Res.BERRY:
			# Quelqu'un est passé avant. Pas de drame : il redécidera.
			p.abandon()
			return
		map.set_res(p.x, p.y, Tiles.Res.NONE)
		_start_eat(p, tick)
	else:
		p.abandon()


## Fin de la phase sur place.
static func complete(p: Pawn, tick: int) -> void:
	match p.intent:
		Kind.EAT:
			p.needs.set_value(Needs.Kind.FOOD, 1.0, tick)
		Kind.SLEEP:
			p.needs.set_value(Needs.Kind.REST, 1.0, tick)
	p.abandon()


# --- Scoring -----------------------------------------------------------

static func _score(p: Pawn, kind: int, tick: int) -> float:
	match kind:
		Kind.EAT:
			return _urgency(p.needs.value(Needs.Kind.FOOD, tick))
		Kind.SLEEP:
			return _urgency(p.needs.value(Needs.Kind.REST, tick))
	return 0.0


## Courbe d'urgence : plate tant que ça va, verticale quand ça urge.
## Le carré suffit — une courbe plus savante ne se verrait pas à l'écran.
static func _urgency(v: float) -> float:
	var lack := 1.0 - v
	return lack * lack


# --- Engagement --------------------------------------------------------

static func _begin(p: Pawn, kind: int, map: SimMap, pathfinder: Pathfinder,
		rng: RandomNumberGenerator, tick: int) -> bool:
	p.intent = kind
	match kind:
		Kind.SLEEP:
			# Pas encore de lits (lot 1d) : on dort où on est.
			p.target = map.index(p.x, p.y)
			_start_sleep(p, tick)
			return true
		Kind.EAT:
			var t := map.nearest_res(Tiles.Res.BERRY, p.x, p.y)
			return t >= 0 and _walk_to(p, t, map, pathfinder, tick)
		Kind.STROLL:
			var t := _stroll_target(p, map, rng)
			return t >= 0 and _walk_to(p, t, map, pathfinder, tick)
	return false


## Met le pawn en route. S'il est déjà sur place, l'arrivée est immédiate —
## sans ça, un pawn debout sur une baie redéciderait indéfiniment d'aller
## la manger sans jamais y toucher. Renvoie false si cette arrivée a
## échoué, pour que l'appelant essaie la candidate suivante.
static func _walk_to(p: Pawn, t: int, map: SimMap, pathfinder: Pathfinder, tick: int) -> bool:
	p.target = t
	if map.index(p.x, p.y) == t:
		arrive(p, map, tick)
		return p.busy_ticks > 0
	var path := pathfinder.find_path(map, p.x, p.y, map.x_of(t), map.y_of(t))
	if path.is_empty():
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


## Manger remplit exactement à 1 au terme de EAT_TICKS, quel que soit le
## point de départ : la pente s'adapte, la durée est fixe.
static func _start_eat(p: Pawn, tick: int) -> void:
	var v := p.needs.value(Needs.Kind.FOOD, tick)
	p.needs.set_rate(Needs.Kind.FOOD, (1.0 - v) / float(EAT_TICKS), tick)
	p.busy_ticks = EAT_TICKS


## Dormir, c'est l'inverse : la pente est fixe, la durée s'adapte. Un pawn
## à moitié reposé dort deux fois moins longtemps.
static func _start_sleep(p: Pawn, tick: int) -> void:
	var v := p.needs.value(Needs.Kind.REST, tick)
	var full := float(Clock.days(SLEEP_DAYS))
	p.needs.set_rate(Needs.Kind.REST, 1.0 / full, tick)
	p.busy_ticks = maxi(1, int((1.0 - v) * full))
