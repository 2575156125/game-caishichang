# features/placement/PlacementController.gd
class_name PlacementController
extends Node2D

## ============================================
## 放置系统控制器 - 协调视图和逻辑
## 这是外部交互的主要接口（大管家）
## ============================================

## 信号：用于通知其他系统发生了什么事
#signal building_placed(building_id: int, building_name: String, positions: Array[Vector2i])## 建筑放置成功时发射，携带建筑ID、名称、占据的所有格子
#
#signal building_removed(building_id: int, positions: Array[Vector2i])## 建筑移除成功时发射，携带建筑ID和之前占据的格子

signal selection_changed(building_data: BuildingData)## 玩家切换选中建筑时发射，携带新选中的建筑数据

signal hover_changed(grid_pos: Vector2i)## 鼠标悬停的格子变化时发射，携带当前悬停的网格坐标


## ============================================
## 导出配置：在编辑器中可以调整的设置
## ============================================

@export var tile_map: TileMapLayer## 目标TileMap层，建筑会画在这个图层上（必须在编辑器中拖入）

@export var building_database: BuildingDatabase## 建筑数据库，包含所有可建造的建筑定义（拖入.tres资源文件）

@export var grid_size: Vector2i = Vector2i(64, 64)## 网格大小，每个格子多少像素（默认64×64）

@export var max_placement_distance: float = 5000.0## 最大放置距离，玩家离多远就不能放建筑了（防止太远误操作）


## ============================================
## 子系统引用：各个功能模块的实例
## ============================================

var grid_system: GridSystem## 网格系统工具：负责像素坐标和网格坐标的互相转换（翻译官）

var placement_logic: PlacementLogic## 放置验证工具：检查"能不能在这里放"的裁判

var building_manager: BuildingManager## 建筑管理器：记录已经放了哪些建筑（账本）

var view: PlacementView## 放置视图：负责显示预览和特效（画师）


var input_handler: PlacementInputHandler## 输入处理器：监听键盘鼠标操作（传令兵）

## ============================================
## 当前状态：运行时变化的变量
## ============================================

var _current_building: BuildingData = null## 当前选中的建筑类型（要造什么），null表示没选中
var _current_rotation: int = 0## 当前旋转角度（0-3：0°、90°、180°、270°）
var _is_enabled: bool = true## 系统是否启用（false时不能放置，比如打开菜单时）


func _ready():
	# 初始化子系统
	_init_systems()
	# 默认选中第一个建筑
	if building_database and not building_database.buildings.is_empty():
		select_building(building_database.buildings[0].id)
		_current_building=building_database.buildings[0]
		print("默认选中："+str(building_database.buildings[0]))
		
	else:
		print("无法获取建筑！")
	print("PlacementController初始化完毕")

func _init_systems():
	"""初始化所有子系统"""
	print("PlacementController"+"初始化所有子系统")
	# 数据/逻辑层
	grid_system = GridSystem.new()
	grid_system.grid_size = grid_size
	
	placement_logic = PlacementLogic.new(tile_map, grid_system)
	placement_logic.max_placement_distance = max_placement_distance
	
	building_manager = BuildingManager.new()
	
	# 视图层
	view = PlacementView.new()
	view.tile_map = tile_map
	view.grid_system = grid_system
	add_child(view)
	
	# 输入层
	input_handler = PlacementInputHandler.new()
	input_handler.controller = self
	add_child(input_handler)


func _process(delta):
	if not _is_enabled or not _current_building:
		return
	
	var mouse_pos = get_global_mouse_position()
	var grid_pos = grid_system.world_to_grid(mouse_pos)
	
	# 更新预览
	var result = placement_logic.can_place_building(
		_current_building, grid_pos, _current_rotation, get_parent().global_position
	)
	view.update_preview(_current_building, grid_pos, _current_rotation, result)
	
	# 发射悬停信号
	hover_changed.emit(grid_pos)


## 公共API

func select_building(building_id: StringName):
	"""选择要放置的建筑类型"""
	print("PlacementController"+"选择要放置的建筑类型")
	var building = building_database.get_building(building_id)
	if building:
		_current_building = building
		_current_rotation = 0
		view.set_building(building)
		selection_changed.emit(building)


func rotate_building():
	"""旋转当前建筑"""
	print("PlacementController"+"旋转当前建筑")
	if _current_building and _current_building.is_rotatable:
		_current_rotation = (_current_rotation + 1) % 4


func try_place_at(grid_pos: Vector2i) -> bool:
	"""尝试在指定位置放置建筑"""
	print("PlacementController"+"尝试在指定位置放置建筑")
	if not _current_building:
		print("未选中建筑")
		return false
	
	var result = placement_logic.can_place_building(
		_current_building, grid_pos, _current_rotation, get_parent().global_position
	)
	print("可放置判断结果："+str(result))
	if not result.success:
		view.show_placement_error(result.error)
		return false
	
	# 执行放置
	var layout = _current_building.get_rotated_layout(_current_rotation)
	print("执行放置")
	# 1. 设置TileMap
	for rel_pos in layout.keys():
		var world_pos = grid_pos + rel_pos
		var atlas_coord = layout[rel_pos]
		tile_map.set_cell(world_pos, 0, atlas_coord, 0)
	
	# 2. 注册建筑实例
	var positions = result.valid_positions
	var id = building_manager.register_building(
		_current_building, grid_pos, _current_rotation, positions,self
	)
	
	# 3. 视觉反馈
	#view.play_placement_effect(grid_pos)
	
	EventBus.building_placed.emit(int(id), _current_building.display_name, positions)
	print("放置建筑: ", _current_building.display_name, " at ", grid_pos)
	print("   positions 类型: ", typeof(positions), " 值: ", positions)
	return true


func try_remove_at(grid_pos: Vector2i) -> bool:
	"""尝试移除指定位置的建筑"""
	print("PlacementController"+"尝试移除指定位置的建筑")
	var instance = building_manager.get_building_at(grid_pos)
	if not instance:
		# 尝试移除单个地块
		if placement_logic.can_remove_at(grid_pos):
			tile_map.erase_cell(grid_pos)
			return true
		return false
	
	# 移除整个建筑
	var positions = instance.occupied_positions.duplicate()
	
	# 1. 从TileMap移除所有地块
	for pos in positions:
		tile_map.erase_cell(pos)
	
	# 2. 从管理器移除
	building_manager.remove_building_by_id(instance.id)
	
	EventBus.building_removed.emit(instance.id, positions)
	print("移除建筑: ", instance.data.display_name)
	return true


func get_current_building() -> BuildingData:
	return _current_building


func enable():
	_is_enabled = true
	view.show()


func disable():
	_is_enabled = false
	view.hide()


func save_state() -> Dictionary:
	"""保存当前放置状态"""
	print("PlacementController"+"保存当前放置状态")
	var buildings_data = []
	for instance in building_manager.get_all_buildings():
		buildings_data.append({
			"id": instance.id,
			"building_id": instance.data.id,
			"anchor": {"x": instance.anchor.x, "y": instance.anchor.y},
			"rotation": instance.rotation
		})
	
	return {
		"buildings": buildings_data,
		"next_id": building_manager._next_id
	}


func load_state(data: Dictionary):
	"""加载放置状态"""
	print("PlacementController"+"加载放置状态")
	# 清除现有
	for id in building_manager._building_instances.keys():
		var instance = building_manager._building_instances[id]
		for pos in instance.occupied_positions:
			tile_map.erase_cell(pos)
	building_manager = BuildingManager.new()  # 重置
	
	# 重新放置
	for b_data in data.get("buildings", []):
		var building_id = StringName(b_data.building_id)
		var building = building_database.get_building(building_id)
		if building:
			var anchor = Vector2i(b_data.anchor.x, b_data.anchor.y)
			var rotation = b_data.rotation
			
			# 直接放置，不检查（假设数据已验证）
			var layout = building.get_rotated_layout(rotation)
			for rel_pos in layout.keys():
				var world_pos = anchor + rel_pos
				var atlas_coord = layout[rel_pos]
				tile_map.set_cell(world_pos, 0, atlas_coord, 0)
			
			var positions = building.get_world_positions(anchor, rotation)
			building_manager.register_building(building, anchor, rotation, positions)
	
	building_manager._next_id = data.get("next_id", 0)
