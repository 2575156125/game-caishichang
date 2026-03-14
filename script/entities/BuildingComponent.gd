class_name BuildingComponent
extends Node

signal resource_produced(resource_type: String, amount: int)
signal state_changed(new_state: Dictionary)

@export var building_name: String = "Unknown Building"
@export var is_active: bool = true

var building_data: BuildingData
var grid_position: Vector2i
var placed_time: float = 0.0

func _ready():
	placed_time = Time.get_time_dict_from_system()["second"]
	setup()

# 子类重写此方法进行初始化
func setup():
	pass

# 子类重写此方法实现每帧逻辑（如果需要）
func update(delta: float):
	pass

# 子类重写此方法实现定时逻辑
func on_tick():
	pass

func get_save_data() -> Dictionary:
	return {
		"building_name": building_name,
		"is_active": is_active,
		"grid_position": [grid_position.x, grid_position.y],
		"placed_time": placed_time
	}

func load_save_data(data: Dictionary):
	building_name = data.get("building_name", building_name)
	is_active = data.get("is_active", true)
	var pos = data.get("grid_position", [0, 0])
	grid_position = Vector2i(pos[0], pos[1])
	placed_time = data.get("placed_time", 0.0)
