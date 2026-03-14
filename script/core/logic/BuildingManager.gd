# core/logic/BuildingManager.gd
class_name BuildingManager
extends RefCounted

## 管理已放置的建筑实例

var _building_instances: Dictionary = {}  # id -> BuildingInstance
var _grid_to_building: Dictionary = {}      # Vector2i -> building_id
var _next_id: int = 0

##注册新建筑实例，返回实例ID
func register_building(building_data: BuildingData, anchor: Vector2i, 
					  rotation: int, positions: Array[Vector2i]) -> int:
	""""""
	var id = _next_id
	_next_id += 1
	
	var instance = BuildingInstance.new()
	instance.id = id
	instance.data = building_data
	instance.anchor = anchor
	instance.rotation = rotation
	instance.occupied_positions = positions
	
	_building_instances[id] = instance
	for pos in positions:
		_grid_to_building[pos] = id
	
	return id


func remove_building_at(grid_pos: Vector2i) -> bool:
	"""移除指定位置的建筑（如果是多地块则移除整个建筑）"""
	if not _grid_to_building.has(grid_pos):
		return false
	
	var id = _grid_to_building[grid_pos]
	return remove_building_by_id(id)


func remove_building_by_id(id: int) -> bool:
	"""通过ID移除建筑"""
	if not _building_instances.has(id):
		return false
	
	var instance = _building_instances[id]
	
	# 清理网格映射
	for pos in instance.occupied_positions:
		_grid_to_building.erase(pos)
	
	_building_instances.erase(id)
	return true


func get_building_at(grid_pos: Vector2i) -> BuildingInstance:
	"""获取指定位置的建筑实例"""
	if not _grid_to_building.has(grid_pos):
		return null
	var id = _grid_to_building[grid_pos]
	return _building_instances.get(id)


func get_all_buildings() -> Array[BuildingInstance]:
	return _building_instances.values()


func is_position_occupied_by_building(grid_pos: Vector2i) -> bool:
	return _grid_to_building.has(grid_pos)

func get_building_by_id(id: int) -> BuildingInstance:
	"""通过ID获取建筑实例"""
	return _building_instances.get(id)

# 建筑实例数据类
class BuildingInstance:
	var id: int
	var data: BuildingData
	var anchor: Vector2i
	var rotation: int
	var occupied_positions: Array[Vector2i]
	var custom_data: Dictionary = {}  # 运行时自定义数据（如血量、等级等）
