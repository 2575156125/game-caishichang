# core/data/BuildingDatabase.gd
class_name BuildingDatabase
extends Resource

## 建筑数据库 - 存储所有建筑定义
## 可作为资源文件在编辑器中配置

@export var buildings: Array[BuildingData] = []

var _by_id: Dictionary = {}
var _by_category: Dictionary = {}


func _init():
	_build_index()


func _build_index():
	"""构建索引"""
	_by_id.clear()
	_by_category.clear()
	
	for building in buildings:
		_by_id[building.id] = building
		
		if not _by_category.has(building.category):
			_by_category[building.category] = []
		_by_category[building.category].append(building)


func get_building(id: StringName) -> BuildingData:
	return _by_id.get(id)


func get_by_category(category: String) -> Array[BuildingData]:
	return _by_category.get(category, [])


func get_all_ids() -> Array[StringName]:
	return _by_id.keys()


func get_all_categories() -> Array[String]:
	return _by_category.keys()
