# core/data/BuildingData.gd
class_name BuildingData
extends Resource

## 建筑数据定义 - 纯数据，无逻辑

@export var id: StringName ##建筑id
@export var display_name: String ##显示的名称
@export var description: String ##建筑描述
@export var size: Vector2i = Vector2i(1, 1) ##建筑大小，默认1x1
@export var category: String = "default" ##建筑类别
@export var build_cost: Dictionary = {}  ## {资源名: 数量} ##建筑建造资源


@export var tile_layout: Dictionary = {} ## 地块布局：相对坐标 -> 图集坐标

@export var is_rotatable: bool = true ##可旋转的
@export var max_stack: int = 1 ##可旋转的

func _init(p_id: StringName = &"", p_name: String = "", p_size: Vector2i = Vector2i.ONE):
	id = p_id
	display_name = p_name
	size = p_size


func get_rotated_layout(rotation: int) -> Dictionary:
	"""获取旋转后的布局 (0-3: 0°,90°,180°,270°)"""
	if not is_rotatable or rotation == 0:
		return tile_layout
	
	var rotated := {}
	var rot = rotation % 4
	
	# 显式声明类型，解决类型推断错误
	for rel_pos: Vector2i in tile_layout.keys():
		var atlas_coord: Vector2i = tile_layout[rel_pos]
		var new_pos: Vector2i = rel_pos
		
		match rot:
			1: # 90°
				new_pos = Vector2i(size.y - 1 - rel_pos.y, rel_pos.x)
			2: # 180°
				new_pos = Vector2i(size.x - 1 - rel_pos.x, size.y - 1 - rel_pos.y)
			3: # 270°
				new_pos = Vector2i(rel_pos.y, size.x - 1 - rel_pos.x)
		
		rotated[new_pos] = atlas_coord
	
	return rotated


func get_world_positions(anchor: Vector2i, rotation: int) -> Array[Vector2i]:
	"""获取建筑占据的所有世界坐标"""
	var positions: Array[Vector2i] = []
	var layout = get_rotated_layout(rotation)
	
	# 同样显式声明类型
	for rel_pos: Vector2i in layout.keys():
		positions.append(anchor + rel_pos)
	
	return positions

func _to_string() -> String:
	return "id:"+str(id)+"//display_name:"+str(display_name)+"//description:"+str(description)+"//size:"+str(size[0])+"."+str(size[1])
