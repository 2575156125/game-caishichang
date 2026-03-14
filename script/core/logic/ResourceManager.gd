class_name ResourceManager
extends Node

signal resource_changed(resource_type: String, new_amount: int, delta: int)

var resources: Dictionary = {
	"mineral": 0,
	"gold": 0,
	"energy": 0
}

var resource_limits: Dictionary = {
	"mineral": 9999,
	"gold": 9999,
	"energy": 9999
}

func _ready():
	pass

func add_resource(type: String, amount: int) -> int:
	if not resources.has(type):
		resources[type] = 0
		resource_limits[type] = 9999
	
	var current = resources[type]
	var limit = resource_limits[type]
	var actual_add = min(amount, limit - current)
	
	resources[type] += actual_add
	
	if actual_add > 0:
		emit_signal("resource_changed", type, resources[type], actual_add)
	
	return actual_add  # 返回实际添加的数量（可能因上限而减少）

func consume_resource(type: String, amount: int) -> bool:
	if not resources.has(type) or resources[type] < amount:
		return false
	
	resources[type] -= amount
	emit_signal("resource_changed", type, resources[type], -amount)
	return true

func get_resource(type: String) -> int:
	return resources.get(type, 0)

func set_limit(type: String, limit: int):
	resource_limits[type] = limit

func get_save_data() -> Dictionary:
	return {
		"resources": resources.duplicate(),
		"limits": resource_limits.duplicate()
	}

func load_save_data(data: Dictionary):
	resources = data.get("resources", {})
	resource_limits = data.get("limits", {})
