class_name Prop
extends RefCounted

## Une entité posée sur la carte, qui persiste. Peut être :
## - naturelle (arbre) : née built=true, retirée par récolte
## - construite (lit, feu) : née built=false, activée en fin de chantier
##
## Occupe un footprint (défaut 1×1), ancré sur `tile` (coin haut-gauche).
## Le registre Props marque `blocked_by_prop` de SimMap à la pose et le
## démarque au retrait — la marchabilité reste à SimMap (C1 : Prop ne
## fait pas de A*).

enum Kind {
	BED = 0,
	CAMPFIRE = 1,
	TREE = 2,
}

var id: int = 0
var kind: int = Kind.BED
var tile: int = -1
var built: bool = false

## Pawn qui occupe ou a réservé l'entité. 0 = libre.
var reserved_by: int = 0


func footprint() -> Vector2i:
	return PropDefs.footprint(kind)


func is_free() -> bool:
	return built and reserved_by == 0


func cost() -> int:
	return PropDefs.cost(kind)


func work_ticks() -> int:
	return PropDefs.build_ticks(kind)


func to_dict() -> Dictionary:
	return {"id": id, "k": kind, "t": tile, "b": built, "r": reserved_by}


static func from_dict(d: Dictionary) -> Prop:
	var p := Prop.new()
	p.id = int(d["id"])
	p.kind = int(d["k"])
	p.tile = int(d["t"])
	p.built = bool(d["b"])
	p.reserved_by = int(d["r"])
	return p
