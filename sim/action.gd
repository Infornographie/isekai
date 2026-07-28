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
	COOK = 7,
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
## Raideur de la courbe de sommeil. Exposant élevé = il faut être à bout ;
## exposant faible = la moindre fatigue suffit. C'est l'écart entre les
## deux qui fait la différence entre une sieste et une nuit.
##
## De jour, il faut tomber sous ~15 % de repos pour battre le travail.
## De nuit, ~5 % de fatigue suffit : la colonie se couche ensemble.
const SLEEP_EXP_DAY := 6.0
const SLEEP_EXP_NIGHT := 0.4

const COOK_TICKS := 70

## Une fournée : 2 rations brutes entrent, 2 repas sortent. La cuisine ne
## multiplie pas la quantité, elle multiplie la VALEUR (cf. plus bas).
const COOK_RAW := 2
const COOK_MEALS := 2

## Ce qu'un repas rend au besoin de faim. Du brut ne comble pas un
## estomac vide : c'est toute la raison d'être du feu de camp.
const RAW_NUTRITION := 0.45
const MEAL_NUTRITION := 1.0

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
		[_score(p, Kind.COOK, sim), Kind.COOK],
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
		Kind.COOK:
			var fire := sim.buildings.at(p.target)
			if fire == null or not fire.built \
					or int(sim.stock.get(Sim.R_FOOD, 0)) < COOK_RAW:
				_release_job(p, sim)
				p.abandon()
				return
			# Les rations partent au feu tout de suite : elles ne doivent
			# pas être mangeables pendant la cuisson.
			sim.stock[Sim.R_FOOD] = int(sim.stock[Sim.R_FOOD]) - COOK_RAW
			sim.board.complete(p.job_id)
			p.job_id = 0
			p.busy_ticks = COOK_TICKS
		_:
			p.abandon()


## Fin de la phase sur place.
static func complete(p: Pawn, sim: Sim) -> void:
	var tick := sim.tick_count
	match p.intent:
		Kind.EAT:
			# Un repas d'abord, du brut à défaut. Le stock a pu se vider
			# pendant qu'il mangeait : dans ce cas il ne gagne rien et
			# repartira chercher.
			var gain := 0.0
			if int(sim.stock.get(Sim.R_MEAL, 0)) > 0:
				sim.stock[Sim.R_MEAL] = int(sim.stock[Sim.R_MEAL]) - 1
				gain = MEAL_NUTRITION
			elif int(sim.stock.get(Sim.R_FOOD, 0)) > 0:
				sim.stock[Sim.R_FOOD] = int(sim.stock[Sim.R_FOOD]) - 1
				gain = RAW_NUTRITION
			if gain > 0.0:
				var v := p.needs.value(Needs.Kind.FOOD, tick)
				p.needs.set_value(Needs.Kind.FOOD, v + gain, tick)
		Kind.SLEEP:
			p.needs.set_value(Needs.Kind.REST, 1.0, tick)
			_release_bed(p, sim)
		Kind.CHOP:
			sim.stock[Sim.R_WOOD] = int(sim.stock.get(Sim.R_WOOD, 0)) + 1
		Kind.COOK:
			sim.stock[Sim.R_MEAL] = int(sim.stock.get(Sim.R_MEAL, 0)) + COOK_MEALS
		Kind.BUILD:
			var b := sim.buildings.at(p.target)
			if b != null:
				b.built = true
				sim.sync_cook_jobs()
	p.abandon()


# --- Scoring -----------------------------------------------------------

static func _score(p: Pawn, kind: int, sim: Sim) -> float:
	var tick := sim.tick_count
	var raw := int(sim.stock.get(Sim.R_FOOD, 0))
	var meals := int(sim.stock.get(Sim.R_MEAL, 0))
	match kind:
		Kind.EAT:
			if raw + meals <= 0:
				return 0.0
			return _urgency(p.needs.value(Needs.Kind.FOOD, tick))
		Kind.SLEEP:
			return _sleep_score(p.needs.value(Needs.Kind.REST, tick),
					Clock.darkness(tick))
		Kind.FORAGE:
			# Le seuil porte sur les réserves totales : un stock de repas
			# bien garni dispense d'aller cueillir.
			if raw + meals >= FORAGE_STOCK_THRESHOLD:
				return 0.0
			return 0.35
		Kind.COOK:
			# Juste sous la cueillette : on remplit le garde-manger avant
			# de cuisiner, mais on cuisine avant de bâtir.
			return 0.34
		Kind.BUILD:
			return 0.32
		Kind.CHOP:
			return 0.30
	return 0.0


## Courbe d'urgence : plate tant que ça va, verticale quand ça urge.
## Le carré suffit — une courbe plus savante ne se verrait pas à l'écran.
static func _urgency(v: float) -> float:
	var lack := 1.0 - v
	return lack * lack


## Le sommeil est le seul besoin qui dépend de l'heure. Ce n'est pas le
## score qu'on amplifie, c'est la RAIDEUR de la courbe : de jour elle est
## presque plate et ne se réveille qu'à l'épuisement, de nuit elle est
## quasi verticale dès la première fatigue.
##
## Un pawn parfaitement reposé garde un score nul quelle que soit
## l'obscurité — sinon il se recoucherait à la seconde où il se lève.
static func _sleep_score(v: float, darkness: float) -> float:
	var lack := 1.0 - v
	if lack <= 0.0:
		return 0.0
	return pow(lack, lerpf(SLEEP_EXP_DAY, SLEEP_EXP_NIGHT, darkness))
	

# --- Engagement --------------------------------------------------------

static func _begin(p: Pawn, kind: int, sim: Sim) -> bool:
	p.intent = kind
	match kind:
		Kind.SLEEP:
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
			# On mange sur place : ce qu'on consomme est décidé à la fin,
			# selon ce qui reste au stock à ce moment-là.
			p.target = sim.map.index(p.x, p.y)
			p.busy_ticks = EAT_TICKS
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
		Kind.COOK:
			var j := sim.board.claim(p.id, Job.Kind.COOK, p.x, p.y,
					sim.map, sim.tick_count)
			if j == null:
				return false
			if int(sim.stock.get(Sim.R_FOOD, 0)) < COOK_RAW:
				sim.board.release(j.id)
				return false
			p.job_id = j.id
			return _walk_to(p, j.target, sim)
		Kind.BUILD:
			var j := sim.board.claim(p.id, Job.Kind.BUILD, p.x, p.y,
					sim.map, sim.tick_count)
			if j == null:
				return false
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


## Dormir : la pente est fixe, la durée s'adapte. Un pawn à moitié reposé
## récupère deux fois plus vite — et un lit divise encore par BED_SPEED.
##
## Mais une nuit se dort en entier. On ne se relève pas à 3 h du matin
## sous prétexte qu'on a fini de récupérer : la durée est étirée jusqu'à
## l'aube. Le besoin est plafonné à 1 (cf. Needs.value), dormir plus
## longtemps que nécessaire ne déborde pas.
static func _start_sleep(p: Pawn, tick: int, in_bed: bool) -> void:
	var v := p.needs.value(Needs.Kind.REST, tick)
	var full := float(Clock.days(SLEEP_DAYS))
	if in_bed:
		full /= BED_SPEED
	p.needs.set_rate(Needs.Kind.REST, 1.0 / full, tick)

	var duration := int((1.0 - v) * full)
	if Clock.is_night(tick):
		duration = maxi(duration, Clock.ticks_until_morning(tick))
	p.busy_ticks = maxi(1, duration)
