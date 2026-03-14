# core/logic/GridSystem.gd
class_name GridSystem
extends RefCounted

## 网格坐标转换系统 - 无状态，纯工具类

var grid_size: Vector2i = Vector2i(64, 64)


func world_to_grid(world_pos: Vector2) -> Vector2i:
	return Vector2i(
		floori(world_pos.x / grid_size.x),
		floori(world_pos.y / grid_size.y)
	)


func grid_to_world(grid_pos: Vector2i) -> Vector2:
	return Vector2(
		grid_pos.x * grid_size.x,
		grid_pos.y * grid_size.y
	)


func get_grid_center(grid_pos: Vector2i) -> Vector2:
	var world = grid_to_world(grid_pos)
	return world + Vector2(grid_size) / 2


func distance_in_grids(pos1: Vector2i, pos2: Vector2i) -> float:
	return pos1.distance_to(pos2)
