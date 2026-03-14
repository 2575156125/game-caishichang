# core/logic/BuildingManager.gd
class_name BuildingManager
extends RefCounted

## ============================================
## 管理已放置的建筑实例和建筑功能组件
## 通过 EventBus 进行跨系统通信，保持解耦
## ============================================

var _building_instances: Dictionary = {}  # id -> BuildingInstance
var _grid_to_building: Dictionary = {}      # Vector2i -> building_id
var _next_id: int = 0

## 建筑组件场景缓存
var _component_scenes: Dictionary = {}      # component_type -> PackedScene

## ============================================
## 核心建筑管理（保持原有功能）
## ============================================

## 注册新建筑实例，返回实例ID
## 修改：增加可选的 parent_node 参数用于挂载组件
func register_building(building_data: BuildingData, anchor: Vector2i, 
					  rotation: int, positions: Array[Vector2i],
					  parent_node: Node = null) -> int:
	var id = _next_id
	_next_id += 1
	
	var instance = BuildingInstance.new()
	instance.id = id
	instance.data = building_data
	instance.anchor = anchor
	instance.rotation = rotation
	instance.occupied_positions = positions
	
	_building_instances[id] = instance
	
	# 建立网格映射
	for pos in positions:
		_grid_to_building[pos] = id
	
	# 如果有父节点，初始化建筑组件
	if parent_node != null:
		print("初始化建筑组件")
		_initialize_building_component(instance, parent_node)
	else:
		print("父节点为空，无法挂载组件")

	
	# 通过 EventBus 广播建筑放置事件
	# 使用已有信号：building_placed(building_id, building_name, position)
	print("buildmanager:"+str(building_data))
	EventBus.building_placed.emit(id, building_data.display_name, positions)
	
	return id

## 移除指定位置的建筑（如果是多地块则移除整个建筑）
func remove_building_at(grid_pos: Vector2i) -> bool:
	if not _grid_to_building.has(grid_pos):
		return false
	
	var id = _grid_to_building[grid_pos]
	return remove_building_by_id(id)

## 通过ID移除建筑
func remove_building_by_id(id: int) -> bool:
	if not _building_instances.has(id):
		return false
	
	var instance = _building_instances[id]
	
	# 清理组件（如果存在）
	_cleanup_building_component(instance)
	
	# 清理网格映射
	for pos in instance.occupied_positions:
		_grid_to_building.erase(pos)
	
	_building_instances.erase(id)
	
	# 通过 EventBus 广播建筑移除事件
	# 使用已有信号：building_removed(building_id)
	EventBus.building_removed.emit(id)
	
	return true

## 获取指定位置的建筑实例
func get_building_at(grid_pos: Vector2i) -> BuildingInstance:
	if not _grid_to_building.has(grid_pos):
		return null
	var id = _grid_to_building[grid_pos]
	return _building_instances.get(id)

## 通过ID获取建筑实例
func get_building_by_id(id: int) -> BuildingInstance:
	return _building_instances.get(id)

## 获取全部建筑
func get_all_buildings() -> Array[BuildingInstance]:
	return _building_instances.values()

## 检查位置是否被建筑占用
func is_position_occupied_by_building(grid_pos: Vector2i) -> bool:
	return _grid_to_building.has(grid_pos)

## ============================================
## 建筑组件系统（新增功能）
## ============================================

## 注册建筑组件场景
func register_component_scene(component_type: String, scene: PackedScene):
	_component_scenes[component_type] = scene

## 注册建筑组件脚本（用于代码生成的组件）
func register_component_script(component_type: String, script: GDScript):
	_component_scenes[component_type] = script

## 为建筑实例初始化功能组件
func _initialize_building_component(instance: BuildingInstance, parent_node: Node):
	var component_type = instance.data.category
	print("buildmanager:为建筑实例初始化功能组件")
	if component_type == "basic" or component_type.is_empty():
		return  # 基础建筑不需要特殊组件
	
	var component: BuildingComponent = null
	
	# 根据类型创建对应组件
	match component_type:
		"miner":
			component = MinerComponent.new()
		_:
			# 尝试从注册表创建
			if _component_scenes.has(component_type):
				var template = _component_scenes[component_type]
				if template is GDScript:
					component = template.new()
				elif template is PackedScene:
					component = template.instantiate()
	
	if component != null:
		component.building_data = instance.data
		component.grid_position = instance.anchor
		component.name = "Component_%s_%d" % [component_type, instance.id]
		
		# 连接资源生产信号到 EventBus
		component.resource_produced.connect(
			func(type, amount): _on_resource_produced(instance.id, type, amount)
		)
		
		parent_node.add_child(component)
		instance.component = component
		
		# 存储组件引用到 custom_data 以便保存
		instance.custom_data["component_type"] = component_type

## 清理建筑组件
func _cleanup_building_component(instance: BuildingInstance):
	if instance.component != null and is_instance_valid(instance.component):
		instance.component.queue_free()
		instance.component = null

## 资源生产处理 - 转发到 EventBus
func _on_resource_produced(building_id: int, resource_type: String, amount: int):
	# 使用 EventBus 的新增信号广播资源生产事件
	EventBus.building_resource_produced.emit(building_id, resource_type, amount)

## ============================================
## 组件查询接口（新增）
## ============================================

## 获取指定类型的所有建筑组件
func get_buildings_by_component_type(component_type: String) -> Array[BuildingInstance]:
	var result: Array[BuildingInstance] = []
	for instance in _building_instances.values():
		if instance.data.component_type == component_type:
			result.append(instance)
	return result

## 获取建筑的功能组件（如果存在）
func get_building_component(building_id: int) -> BuildingComponent:
	var instance = _building_instances.get(building_id)
	if instance != null:
		return instance.component
	return null

## 获取指定位置建筑的功能组件
func get_component_at(grid_pos: Vector2i) -> BuildingComponent:
	var instance = get_building_at(grid_pos)
	if instance != null:
		return instance.component
	return null

## ============================================
## 保存/加载支持（增强）
## ============================================

## 获取所有建筑的保存数据
func get_save_data() -> Array[Dictionary]:
	var save_data: Array[Dictionary] = []
	for instance in _building_instances.values():
		var data = {
			"id": instance.id,
			"building_id": instance.data.building_id if instance.data != null else "",
			"anchor": [instance.anchor.x, instance.anchor.y],
			"rotation": instance.rotation,
			"occupied_positions": _positions_to_array(instance.occupied_positions),
			"custom_data": instance.custom_data.duplicate()
		}
		
		# 保存组件状态
		if instance.component != null:
			data["component_state"] = instance.component.get_save_data()
		
		save_data.append(data)
	return save_data

## 从保存数据恢复建筑（需要配合 BuildingData 资源使用）
func load_from_save(data_array: Array[Dictionary], 
				   building_data_map: Dictionary,  # building_id -> BuildingData
				   parent_node_provider: Callable) -> void:
	# 清除现有建筑
	clear_all_buildings()
	
	for data in data_array:
		var building_id_str = data.get("building_id", "")
		var building_data = building_data_map.get(building_id_str)
		
		if building_data == null:
			push_warning("Building data not found for id: " + building_id_str)
			continue
		
		var anchor = Vector2i(data.anchor[0], data.anchor[1])
		var positions = _array_to_positions(data.occupied_positions)
		var rotation = data.get("rotation", 0)
		
		# 获取父节点（通过回调函数，由调用方提供建筑数据和位置信息）
		var parent_node = parent_node_provider.call(building_data, anchor, rotation)
		
		# 注册建筑
		var instance_id = register_building(building_data, anchor, rotation, positions, parent_node)
		
		# 恢复自定义数据
		if data.has("custom_data"):
			_building_instances[instance_id].custom_data = data.custom_data.duplicate()
		
		# 恢复组件状态
		if data.has("component_state") and _building_instances[instance_id].component != null:
			_building_instances[instance_id].component.load_save_data(data.component_state)

## 清除所有建筑
func clear_all_buildings():
	var ids = _building_instances.keys()
	for id in ids:
		remove_building_by_id(id)
	_next_id = 0

## ============================================
## 辅助方法
## ============================================

func _positions_to_array(positions: Array[Vector2i]) -> Array:
	var result = []
	for pos in positions:
		result.append([pos.x, pos.y])
	return result

func _array_to_positions(array: Array) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for item in array:
		result.append(Vector2i(item[0], item[1]))
	return result

## ============================================
## 建筑实例数据类（增强）
## ============================================

class BuildingInstance:
	var id: int
	var data: BuildingData
	var anchor: Vector2i
	var rotation: int
	var occupied_positions: Array[Vector2i]
	var custom_data: Dictionary = {}  # 运行时自定义数据（如血量、等级等）
	var component: BuildingComponent = null  # 功能组件引用（新增）
