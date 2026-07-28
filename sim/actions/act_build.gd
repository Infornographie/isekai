class_name ActBuild
extends RefCounted

## Construire un bâtiment. Le coût en bois est prélevé à l'arrivée (D31).


static func score(_p: Pawn, _sim: Sim) -> float:
	return 0.32


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.BUILD, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	var b := sim.buildings.at(j.target)
	if b == null or b.built or int(sim.stock.get(Sim.R_WOOD, 0)) < b.cost():
		sim.board.release(j.id)
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var b := sim.buildings.at(p.target)
	if b == null or b.built or int(sim.stock.get(Sim.R_WOOD, 0)) < b.cost():
		return false
	sim.stock[Sim.R_WOOD] = int(sim.stock[Sim.R_WOOD]) - b.cost()
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = b.work_ticks()
	return true


static func complete(p: Pawn, sim: Sim) -> void:
	var b := sim.buildings.at(p.target)
	if b != null:
		b.built = true
		sim.sync_cook_jobs()
