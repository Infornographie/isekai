class_name ActForage
extends RefCounted

## Cueillir des baies. Survie automatique : les pawns cueillent tant que
## le stock total est sous le seuil.


static func score(_p: Pawn, sim: Sim) -> float:
	var raw := int(sim.stock.get(Sim.R_FOOD, 0))
	var meals := int(sim.stock.get(Sim.R_MEAL, 0))
	if raw + meals >= ResourceDefs.FORAGE_STOCK_THRESHOLD:
		return 0.0
	return 0.35


static func begin(p: Pawn, sim: Sim) -> bool:
	var j := sim.board.claim(p.id, Job.Kind.FORAGE, p.x, p.y,
			sim.map, sim.tick_count)
	if j == null:
		return false
	p.job_id = j.id
	return Action.walk_to(p, j.target, sim)


static func arrive(p: Pawn, sim: Sim) -> bool:
	var tx := sim.map.x_of(p.target)
	var ty := sim.map.y_of(p.target)
	if sim.map.res_at(tx, ty) != Tiles.Res.BERRY:
		return false
	sim.map.set_res(tx, ty, Tiles.Res.NONE)
	sim.stock[Sim.R_FOOD] = int(sim.stock.get(Sim.R_FOOD, 0)) + 1
	sim.board.complete(p.job_id)
	p.job_id = 0
	p.busy_ticks = ResourceDefs.FORAGE_TICKS
	return true


## Rien à produire : la baie est déjà au stock depuis l'arrivée.
