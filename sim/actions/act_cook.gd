class_name ActCook
extends RefCounted

## Cuisiner. Les rations partent au feu à l'arrivée (D34).


static func score(_p: Pawn, _sim: Sim) -> float:
	return 0.34


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.COOK, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	if int(sim.stock.get(Sim.R_FOOD, 0)) < ResourceDefs.COOK_RAW:
		sim.board.release(j.id)
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var fire := sim.buildings.at(p.target)
	if fire == null or not fire.built \
			or int(sim.stock.get(Sim.R_FOOD, 0)) < ResourceDefs.COOK_RAW:
		return false
	sim.stock[Sim.R_FOOD] = int(sim.stock[Sim.R_FOOD]) - ResourceDefs.COOK_RAW
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = ResourceDefs.COOK_TICKS
	return true


static func complete(_p: Pawn, sim: Sim) -> void:
	sim.stock[Sim.R_MEAL] = int(sim.stock.get(Sim.R_MEAL, 0)) + ResourceDefs.COOK_MEALS
