# Main.gd
extends Node2D

@onready var placement_controller: PlacementController = $PlacementController

func _ready():
	# 配置建筑数据库（或在编辑器中预设）
	var db = BuildingDatabase.new()
	
	# 添加2x2小屋
	var house = BuildingData.new(&"house", "小屋", Vector2i(2, 2))
	house.tile_layout = {
		Vector2i(0, 0): Vector2i(0, 0),
		Vector2i(1, 0): Vector2i(1, 0),
		Vector2i(0, 1): Vector2i(0, 1),
		Vector2i(1, 1): Vector2i(1, 1),
	}
	house.category = "住宅"
	db.buildings.append(house)
	
	# 添加1x1树
	var tree = BuildingData.new(&"tree", "树", Vector2i(1, 1))
	tree.tile_layout = {Vector2i(0, 0): Vector2i(5, 0)}
	tree.category = "装饰"
	db.buildings.append(tree)
	
	placement_controller.building_database = db
	placement_controller.tile_map = $TileMapLayer
	
	# 连接信号
	placement_controller.building_placed.connect(_on_building_placed)


func _on_building_placed(id: int, name: String, positions: Array[Vector2i]):
	print("建筑放置成功: ", name, " ID:", id)
