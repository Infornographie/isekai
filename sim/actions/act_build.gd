class_name ActBuild
extends RefCounted

## Construire un Prop (lit, feu). Le coût en bois est prélevé à l'arrivée (D31).


static func score(_p: Pawn, _sim: Sim) -> float:
	return 0.32


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.BUILD, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	var prop := sim.props.at(j.target)
	if prop == null or prop.built or int(sim.stock.get(Sim.R_WOOD, 0)) < prop.cost():
		sim.board.release(j.id)
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var prop := sim.props.at(p.target)
	if prop == null or prop.built or int(sim.stock.get(Sim.R_WOOD, 0)) < prop.cost():
		return false
	sim.stock[Sim.R_WOOD] = int(sim.stock[Sim.R_WOOD]) - prop.cost()
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = prop.work_ticks()
	return true


static func complete(p: Pawn, sim: Sim) -> void:
	var prop := sim.props.at(p.target)
	if prop != null:
		prop.built = true
		sim.sync_cook_jobs()
