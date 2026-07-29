class_name ActSleep
extends RefCounted

## Dormir. Le seul besoin qui dépend de l'heure : de nuit la courbe
## s'adoucit, la moindre fatigue suffit. De jour il faut être épuisé.
## Une nuit se dort en entier — on ne se relève pas à 3 h du matin.

## Durée d'un sommeil complet (0 -> 1), en jours de jeu.
const SLEEP_DAYS := 0.35

## Raideur de la courbe. Exposant élevé = quasi-plat, faible = vertical.
const EXP_DAY := 6.0
const EXP_NIGHT := 0.4


static func score(p: Pawn, sim: Sim) -> float:
	return sleep_score(p.needs.value(Needs.Kind.REST, sim.tick_count),
			Clock.darkness(sim.tick_count))


## Exposée pour les tests : le score dépend du repos ET de l'obscurité.
## Un pawn parfaitement reposé garde un score nul quelle que soit
## l'obscurité — sinon il se recoucherait à la seconde où il se lève.
static func sleep_score(v: float, darkness: float) -> float:
	var lack := 1.0 - v
	if lack <= 0.0:
		return 0.0
	return pow(lack, lerpf(EXP_DAY, EXP_NIGHT, darkness))


static func begin(p: Pawn, sim: Sim) -> bool:
	var bed := sim.buildings.nearest_free(Building.Kind.BED, p.x, p.y, sim.map)
	if bed != null:
		bed.reserved_by = p.id
		p.bed_id = bed.id
		if Action.walk_to(p, bed.tile, sim):
			return true
		Action.release_bed(p, sim)
	# Pas de lit : on dort sur place.
	p.target = sim.map.index(p.x, p.y)
	_start_sleep(p, sim.tick_count, false)
	return true


## Arrivé au lit réservé.
static func arrive(p: Pawn, sim: Sim) -> bool:
	_start_sleep(p, sim.tick_count, true)
	return true


static func complete(p: Pawn, sim: Sim) -> void:
	p.needs.set_value(Needs.Kind.REST, 1.0, sim.tick_count)
	Action.release_bed(p, sim)


## Dormir : la pente est fixe, la durée s'adapte. Un pawn à moitié reposé
## récupère deux fois plus vite — et un lit divise encore par BED_SPEED.
## Une nuit se dort en entier : la durée est étirée jusqu'à l'aube.
static func _start_sleep(p: Pawn, tick: int, in_bed: bool) -> void:
	var v := p.needs.value(Needs.Kind.REST, tick)
	var full := float(Clock.days(SLEEP_DAYS))
	if in_bed:
		full /= BuildingDefs.BED_SPEED
	p.needs.set_rate(Needs.Kind.REST, 1.0 / full, tick)

	var duration := int((1.0 - v) * full)
	if Clock.is_night(tick):
		duration = maxi(duration, Clock.ticks_until_morning(tick))
	p.busy_ticks = maxi(1, duration)
