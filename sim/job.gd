class_name Job
extends RefCounted

## Une intention localisée que n'importe quel pawn peut prendre. Données
## pures (C1). C'est la file qui est intelligente, pas le job.
##
## La cible est en indice plat de tuile (comme la carte, comme les chemins).
## Un job réservé porte l'id du pawn : c'est une réservation "molle" — si
## le pawn disparaît, on ne peut plus la faire tomber, mais un job qu'on
## n'a jamais vu réussir en 30 secondes est libéré par la file elle-même.

enum Kind {
	FORAGE = 0,
	CHOP = 1,
	BUILD = 2,
	COOK = 3,
}

## Durée maximale d'une réservation. Un pawn qui n'a pas achevé son job
## dans ce délai est présumé bloqué : la file libère et un autre reprend.
## C'est la seule tolérance aux bugs de l'IA — préférable à un log qu'on
## ne lit pas.
const STALE_TICKS := 300

var id: int = 0
var kind: int = Kind.FORAGE
var target: int = -1
var claimed_by: int = 0
var claimed_at: int = 0


func is_free() -> bool:
	return claimed_by == 0


func to_dict() -> Dictionary:
	return {"id": id, "k": kind, "t": target, "cb": claimed_by, "ca": claimed_at}


static func from_dict(d: Dictionary) -> Job:
	var j := Job.new()
	j.id = int(d["id"])
	j.kind = int(d["k"])
	j.target = int(d["t"])
	j.claimed_by = int(d["cb"])
	j.claimed_at = int(d["ca"])
	return j
