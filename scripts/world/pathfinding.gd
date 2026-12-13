class_name Pathfinder
extends RefCounted
## AStarGrid2D on the town grid (GDD 5). Buildings, water and trees are solid.

var map: TownMap
var astar := AStarGrid2D.new()


func _init(town: TownMap) -> void:
	map = town
	astar.region = Rect2i(0, 0, town.size, town.size)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for y in town.size:
		for x in town.size:
			var c := Vector2i(x, y)
			if not town.is_walkable(c):
				astar.set_point_solid(c, true)
			elif town.tile(c) == "=" or town.tile(c) == "p":
				astar.set_point_weight_scale(c, 0.8)  # people prefer roads and plazas


## Cells from `from` to `to` (both included). A non-walkable target is replaced by its door / nearest cell.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var a := map.nearest_walkable(from)
	var b := map.nearest_walkable(to)
	return astar.get_id_path(a, b)


## World points (tile centres) for a path, starting after the first cell.
func world_path(from: Vector2i, to: Vector2i) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var cells := find_path(from, to)
	for i in range(1, cells.size()):
		out.append(map.cell_to_world(cells[i]))
	return out
