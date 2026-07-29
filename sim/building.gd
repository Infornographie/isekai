class_name Building
extends RefCounted

## Une chose posée sur la carte, qui persiste. Données pures (C1).
##
## Un bâtiment non `built` est un chantier : il occupe la tuile, coûte
## déjà sa place, mais ne sert encore à rien.
##
## Aucun bâtiment ne bloque le passage pour l'instant — on se couche sur
## un lit, on ne le contourne pas. Le jour où on posera des murs, ils
## devront toucher `nav_version` (cf. D25).

enum Kind {
	BED = 0,
	CAMPFIRE = 1,
}

var id: int = 0
var kind: int = Kind.BED
var tile: int = -1
var built: bool = false

## Pawn qui occupe ou a réservé le bâtiment. 0 = libre.
var reserved_by: int = 0


func is_free() -> bool:
	return built and reserved_by == 0


func cost() -> int:
	return BuildingDefs.cost(kind)


func work_ticks() -> int:
	return BuildingDefs.build_ticks(kind)


func to_dict() -> Dictionary:
	return {"id": id, "k": kind, "t": tile, "b": built, "r": reserved_by}


static func from_dict(d: Dictionary) -> Building:
	var b := Building.new()
	b.id = int(d["id"])
	b.kind = int(d["k"])
	b.tile = int(d["t"])
	b.built = bool(d["b"])
	b.reserved_by = int(d["r"])
	return b
