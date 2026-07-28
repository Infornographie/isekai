class_name ActEat
extends RefCounted

## Manger. On mange sur place (pas de déplacement), on consomme au stock.
## Un repas d'abord, du brut à défaut (D33).

const TICKS := 60


static func score(p: Pawn, sim: Sim) -> float:
	var raw := int(sim.stock.get(Sim.R_FOOD, 0))
	var meals := int(sim.stock.get(Sim.R_MEAL, 0))
	if raw + meals <= 0:
		return 0.0
	return Action.urgency(p.needs.value(Needs.Kind.FOOD, sim.tick_count))


static func begin(p: Pawn, sim: Sim) -> bool:
	p.target = sim.map.index(p.x, p.y)
	p.busy_ticks = TICKS
	return true


## Pas d'arrive : EAT démarre sur place.


static func complete(p: Pawn, sim: Sim) -> void:
	var gain := 0.0
	if int(sim.stock.get(Sim.R_MEAL, 0)) > 0:
		sim.stock[Sim.R_MEAL] = int(sim.stock[Sim.R_MEAL]) - 1
		gain = ResourceDefs.MEAL_NUTRITION
	elif int(sim.stock.get(Sim.R_FOOD, 0)) > 0:
		sim.stock[Sim.R_FOOD] = int(sim.stock[Sim.R_FOOD]) - 1
		gain = ResourceDefs.RAW_NUTRITION
	if gain > 0.0:
		var v := p.needs.value(Needs.Kind.FOOD, sim.tick_count)
		p.needs.set_value(Needs.Kind.FOOD, v + gain, sim.tick_count)
