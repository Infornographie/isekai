class_name Pawn
extends RefCounted

## Un habitant. Données pures : pas de Node, pas de position en pixels,
## pas de sprite (C1). Le rendu lit x/y et interpole tout seul.
##
## Le chemin est stocké en indices plats (y * width + x), comme la carte :
## compact, sérialisable tel quel, cohérent avec SimMap.

## Ticks pour franchir une tuile. 3 ticks à 10/s ≈ 3,3 tuiles/seconde.
const MOVE_TICKS := 3

var id: int = 0
var x: int = 0
var y: int = 0

var path := PackedInt32Array()
var path_i: int = 0
var move_ticks: int = 0


func is_moving() -> bool:
	return path_i < path.size()


func stop() -> void:
	path.clear()
	path_i = 0
	move_ticks = 0


## Assigne un chemin déjà calculé (tuile de départ exclue).
func follow(p_path: PackedInt32Array) -> void:
	path = p_path
	path_i = 0
	move_ticks = 0


## Un pas de déplacement. Renvoie true si le pawn a changé de tuile.
func step_movement(map: SimMap) -> bool:
	if not is_moving():
		return false

	move_ticks += 1
	if move_ticks < MOVE_TICKS:
		return false
	move_ticks = 0

	var i := path[path_i]
	path_i += 1

	# La carte a pu changer depuis le calcul du chemin (arbre abattu, mur
	# posé). On ne traverse jamais un obstacle : on abandonne le trajet.
	var nx := map.x_of(i)
	var ny := map.y_of(i)
	if not map.is_walkable(nx, ny):
		stop()
		return false

	x = nx
	y = ny
	if path_i >= path.size():
		stop()
	return true


# --- Sérialisation -----------------------------------------------------

func to_dict() -> Dictionary:
	return {"id": id, "x": x, "y": y, "path": path, "pi": path_i, "mt": move_ticks}


static func from_dict(d: Dictionary) -> Pawn:
	var p := Pawn.new()
	p.id = int(d["id"])
	p.x = int(d["x"])
	p.y = int(d["y"])
	p.path = d["path"]
	p.path_i = int(d["pi"])
	p.move_ticks = int(d["mt"])
	return p
