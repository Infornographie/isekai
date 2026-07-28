class_name ActChop
extends RefCounted

## Couper du bois. Production manuelle : le joueur désigne les arbres.


static func score(_p: Pawn, _sim: Sim) -> float:
	return 0.30


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.CHOP, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var tx := sim.map.x_of(p.target)
	var ty := sim.map.y_of(p.target)
	if sim.map.res_at(tx, ty) != Tiles.Res.TREE:
		return false
	sim.map.set_res(tx, ty, Tiles.Res.NONE)
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = ResourceDefs.CHOP_TICKS
	return true


static func complete(_p: Pawn, sim: Sim) -> void:
	sim.stock[Sim.R_WOOD] = int(sim.stock.get(Sim.R_WOOD, 0)) + 1
