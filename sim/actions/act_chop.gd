class_name ActChop
extends RefCounted

## Couper un arbre. Production manuelle : le joueur désigne les arbres.
## Le job vise la tuile ancre de l'entité (Prop.tile).


static func score(_p: Pawn, _sim: Sim) -> float:
	return 0.30


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.CHOP, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	var prop := sim.props.at(j.target)
	if prop == null or prop.kind != Prop.Kind.TREE:
		sim.board.release(j.id)
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var prop := sim.props.at(p.target)
	if prop == null or prop.kind != Prop.Kind.TREE:
		return false
	sim.props.remove(prop.tile, sim.map)
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = ResourceDefs.CHOP_TICKS
	return true


static func complete(_p: Pawn, sim: Sim) -> void:
	sim.stock[Sim.R_WOOD] = int(sim.stock.get(Sim.R_WOOD, 0)) + 1
