class_name Pathfinder
extends RefCounted

## Enveloppe autour d'AStarGrid2D (un RefCounted du moteur : autorisé dans
## sim/, il n'apporte ni Node ni delta).
##
## C'est un CACHE, pas de l'état : rien ici n'est sauvegardé, tout se
## reconstruit depuis la carte. C'est pour ça que Sim ne le sérialise pas.
##
## Même piège que la texture de terrain : le numéro de version n'a de sens
## qu'à l'intérieur de la vie d'un objet SimMap donné. On compare donc
## AUSSI l'identité de l'objet.

var _grid: AStarGrid2D = null
var _map: SimMap = null
var _version: int = -1


## Chemin de (from) vers (to), en indices plats, tuile de départ EXCLUE.
## Tableau vide si la cible est inatteignable.
func find_path(map: SimMap, from_x: int, from_y: int, to_x: int, to_y: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not map.is_walkable(from_x, from_y) or not map.is_walkable(to_x, to_y):
		return out
	if from_x == to_x and from_y == to_y:
		return out

	_ensure_grid(map)
	var ids := _grid.get_id_path(Vector2i(from_x, from_y), Vector2i(to_x, to_y))
	for k in range(1, ids.size()):
		out.append(map.index(ids[k].x, ids[k].y))
	return out


## DETTE (nommée) : toute modification de la carte invalide la grille
## entière et la reconstruit. Acceptable au proto ; à remplacer par une
## mise à jour ponctuelle du point quand on abattra des arbres en masse.
func _ensure_grid(map: SimMap) -> void:
	if _grid != null and _map == map and _version == map.nav_version:
		return

	_grid = AStarGrid2D.new()
	_grid.region = Rect2i(0, 0, map.width, map.height)
	# Diagonales autorisées seulement si les deux côtés sont libres :
	# sinon les pawns coupent les coins et passent à travers les rochers.
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()

	for y in map.height:
		for x in map.width:
			if not map.is_walkable(x, y):
				_grid.set_point_solid(Vector2i(x, y))

	_map = map
	_version = map.nav_version
