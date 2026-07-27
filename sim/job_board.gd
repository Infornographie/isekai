class_name JobBoard
extends RefCounted

## La file de jobs. Point d'accès unique : `post`, `claim`, `complete`,
## `release`. Aucune référence à Sim ni à Action — la file ne sait pas
## exécuter, elle ne sait qu'attribuer.
##
## Structure : un tableau plat + un index target→job pour éviter de
## reposter deux fois le même job. À 250 pawns et quelques dizaines de
## cibles simultanées, un tableau suffit. Le jour où la file compte des
## milliers de jobs, on paginera par zone.

var jobs: Array[Job] = []
var _by_target := {}
var _next_id: int = 1


func post(kind: int, target: int) -> Job:
	# Un même carreau ne peut pas héberger deux jobs concurrents : on
	# n'abat pas deux fois le même arbre. La clef combine kind et target.
	var key := _key(kind, target)
	if _by_target.has(key):
		return _by_target[key]
	var j := Job.new()
	j.id = _next_id
	_next_id += 1
	j.kind = kind
	j.target = target
	jobs.append(j)
	_by_target[key] = j
	return j

## Retrouve un job par sa cible, ou null. Sert à l'annulation d'un
## chantier par le joueur.
func find(kind: int, target: int) -> Job:
	return _by_target.get(_key(kind, target))

## Meilleur job disponible pour ce pawn, ou null. Le "meilleur", pour
## l'instant, c'est le plus proche à vol d'oiseau. Le filtre `kind` sert
## à ne pas embaucher un bûcheron pour de la cueillette.
func claim(pawn_id: int, kind: int, from_x: int, from_y: int,
		map: SimMap, tick: int) -> Job:
	var best: Job = null
	var best_d := 1 << 30
	for j in jobs:
		if j.kind != kind or not j.is_free():
			continue
		var dx := map.x_of(j.target) - from_x
		var dy := map.y_of(j.target) - from_y
		var d := dx * dx + dy * dy
		if d < best_d:
			best_d = d
			best = j
	if best == null:
		return null
	best.claimed_by = pawn_id
	best.claimed_at = tick
	return best


## Le pawn abandonne son job sans l'avoir fini. Le job redevient
## disponible pour un autre. Aucun log : c'est un cas normal, la carte
## bouge.
func release(job_id: int) -> void:
	for j in jobs:
		if j.id == job_id:
			j.claimed_by = 0
			j.claimed_at = 0
			return


## Job accompli : il quitte la file définitivement.
func complete(job_id: int) -> void:
	for i in jobs.size():
		if jobs[i].id == job_id:
			_by_target.erase(_key(jobs[i].kind, jobs[i].target))
			jobs.remove_at(i)
			return


## Libère les jobs bloqués trop longtemps. Appelé rarement (garbage
## collector du proto).
func sweep_stale(tick: int) -> void:
	for j in jobs:
		if not j.is_free() and tick - j.claimed_at > Job.STALE_TICKS:
			j.claimed_by = 0
			j.claimed_at = 0


func _key(kind: int, target: int) -> int:
	# Suffit tant que kind < 256 et target < 2^24 — largement au-dessus
	# de nos cartes (6144 tuiles). L'encodage est privé à la file.
	return (kind << 24) | target


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	var arr := []
	for j in jobs:
		arr.append(j.to_dict())
	return {"jobs": arr, "next": _next_id}


static func from_dict(d: Dictionary) -> JobBoard:
	var b := JobBoard.new()
	b._next_id = int(d["next"])
	for jd in d["jobs"]:
		var j := Job.from_dict(jd)
		b.jobs.append(j)
		b._by_target[b._key(j.kind, j.target)] = j
	return b
