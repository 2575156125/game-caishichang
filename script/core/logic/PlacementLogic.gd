# core/logic/PlacementLogic.gd
class_name PlacementLogic
extends RefCounted

## 放置验证逻辑 - 与渲染无关，可单元测试

var tile_map: TileMapLayer
var grid_system: GridSystem
var max_placement_distance: float = 5000.0


func _init(p_tile_map: TileMapLayer, p_grid_system: GridSystem):
	tile_map = p_tile_map
	grid_system = p_grid_system

##	验证是否可以放置建筑
##  返回 PlacementResult 包含是否成功及失败原因
func can_place_building(building: BuildingData, anchor: Vector2i, rotation: int, 
						player_pos: Vector2 = Vector2.ZERO) -> PlacementResult:
	"""
	"""
	var result = PlacementResult.new()
	
	# 1. 检查距离
	var world_pos = grid_system.grid_to_world(anchor)
	if world_pos.distance_to(player_pos) > max_placement_distance:
		result.success = false
		result.error = "距离过远"
		return result
	
	# 2. 检查每个位置是否被占用
	var positions = building.get_world_positions(anchor, rotation)
	for pos in positions:
		if _is_position_occupied(pos):
			result.success = false
			result.error = "位置已被占用: " + str(pos)
			result.blocked_positions.append(pos)
			return result
	
	result.success = true
	result.valid_positions = positions
	return result


func _is_position_occupied(grid_pos: Vector2i) -> bool:
	return tile_map.get_cell_atlas_coords(grid_pos) != Vector2i(-1, -1)


func can_remove_at(grid_pos: Vector2i) -> bool:
	"""检查是否可以移除指定位置的地块"""
	return tile_map.get_cell_atlas_coords(grid_pos) != Vector2i(-1, -1)


# 结果类
class PlacementResult:
	var success: bool = false
	var error: String = ""
	var valid_positions: Array[Vector2i] = []
	var blocked_positions: Array[Vector2i] = []
	
	func _to_string() -> String:
		return "判断结果为：
		是否成功：{0}
		错误：{1}
		可用点位长度：{2}
		不可用点位长度：{3}
		".format({0:str(success),1:error,2:valid_positions.size(),3:blocked_positions.size()})
