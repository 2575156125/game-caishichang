# features/placement/PlacementInputHandler.gd
class_name PlacementInputHandler
extends Node

## 输入处理组件 - 将输入转换为控制器命令

var controller: PlacementController

@export var place_action: StringName = &"place_tile"
@export var erase_action: StringName = &"erase_tile"
@export var rotate_action: StringName = &"rotate_tile"
@export var pick_action: StringName = &"pick_tile"


func _input(event: InputEvent):
	if not controller:
		return
	
	# 旋转
	if event.is_action_pressed(rotate_action):
		controller.rotate_building()
		_accept_input()
	
	# 数字键切换建筑（示例）
	if event is InputEventKey and event.pressed:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			var idx = event.keycode - KEY_1
			var buildings = controller.building_database.buildings
			if idx < buildings.size():
				controller.select_building(buildings[idx].id)


func _unhandled_input(event: InputEvent):
	if not controller:
		return
	
	# 放置（单击）
	if event.is_action_pressed(place_action):
		var grid_pos = _get_mouse_grid_pos()
		controller.try_place_at(grid_pos)
		_accept_input()
	
	# 移除
	if event.is_action_pressed(erase_action):
		var grid_pos = _get_mouse_grid_pos()
		controller.try_remove_at(grid_pos)
		_accept_input()


func _get_mouse_grid_pos() -> Vector2i:
	var mouse_pos = controller.get_global_mouse_position()
	return controller.grid_system.world_to_grid(mouse_pos)


func _accept_input():
	controller.get_viewport().set_input_as_handled()
