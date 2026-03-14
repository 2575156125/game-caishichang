# features/placement/PlacementView.gd
class_name PlacementView
extends Node2D

## ============================================
## 放置系统视图 - 负责所有视觉反馈
## 不包含游戏逻辑，只负责显示
## ============================================

## 预览是否处于激活状态
var _is_preview_active: bool = true
## 上次有效的验证结果
var _last_valid_result: PlacementLogic.PlacementResult

const PREVIEW_VALID := Color(0.0, 1.0, 0.0, 0.5)
const PREVIEW_INVALID := Color(1.0, 0.0, 0.0, 0.5)

var tile_map: TileMapLayer
var source: TileSetSource 
var grid_system: GridSystem

var _preview_sprites: Array[Sprite2D] = []
var _current_building: BuildingData = null
var _effect_container: Node2D

func _ready():
	_effect_container = Node2D.new()
	_effect_container.name = "Effects"
	add_child(_effect_container)
	var callable = Callable(self, "_on_building_placed")
	var error = EventBus.building_placed.connect(callable)
	print("view链接建筑放置信号："+str(error))
	## 预创建预览精灵池
	for i in range(20):
		var sprite = Sprite2D.new()
		sprite.z_index = 100
		sprite.centered = false
		sprite.visible = false
		add_child(sprite)
		_preview_sprites.append(sprite)
	
	source = tile_map.tile_set.get_source(3)
	print("PlacementView初始化完毕")

## ============================================
## 信号回调：建筑放置成功后渲染到TileMap
## ============================================
func _on_building_placed(building_id: int, building_name: String, positions: Array[Vector2i]):
	print("\n🔔 _on_building_placed 被调用!")
	print("   building_id: ", building_id)
	print("   building_name: ", building_name)
	print("   positions: ", positions)  ## 这是数组，包含所有占据的格子
	
	## 通过父节点获取 controller
	var controller = get_parent()
	if controller == null:
		push_error("无法获取父节点（PlacementController）")
		return
	
	## 从 controller 获取 building_manager
	var building_manager = controller.building_manager  ## 直接访问，或调用 get_building_manager()
	
	## 🔥 修正：使用 building_id 查询建筑实例
	var instance = building_manager.get_building_by_id(building_id)
	
	if instance == null:
		push_warning("无法找到建筑实例: ", building_id)
		return
	
	## 获取建筑信息
	var building_data = instance.data
	var rotation = instance.rotation
	var anchor = instance.anchor
	
	print("   找到建筑:")
	print("   - 名称: ", building_data.display_name)
	print("   - 旋转: ", rotation)
	print("   - 锚点: ", anchor)
	
	## 获取旋转后的布局
	var layout = building_data.get_rotated_layout(rotation)
	
	## 在 TileMap 上绘制每个地块
	for rel_pos in layout.keys():
		var world_pos = anchor + rel_pos
		var atlas_coord = layout[rel_pos]
		print("   绘制地块: ", world_pos, " -> 图集: ", atlas_coord)
		_draw_tile_to_map(world_pos, atlas_coord)
	
	print("✅ 建筑绘制完成\n")


## ============================================
## 在TileMap上绘制单个地块
## ============================================
func _draw_tile_to_map(grid_pos: Vector2i, atlas_coord: Vector2i):
	if tile_map == null:
		push_error("tile_map 未设置")
		return
	
	## 使用 TileMapLayer.set_cell() 绘制
	tile_map.set_cell(grid_pos, 3, atlas_coord, 0)
	print("[PlacementView] ✅ 绘制成功: ", grid_pos, " 图集: ", atlas_coord)


## ============================================
## 辅助方法：获取建筑实例（需要BuildingManager）
## ============================================
func _get_building_instance(building_id: int) -> Dictionary:
	## 这里简化处理，实际应该通过PlacementController获取BuildingManager
	## 暂时返回模拟数据用于演示
	return {
		"id": building_id,
		"data": _current_building,
		"rotation": 0,
		"anchor": Vector2i.ZERO
	}


## ============================================
## 设置当前选中的建筑
## ============================================
func set_building(building: BuildingData):
	_current_building = building


## ============================================
## 更新预览显示
## ============================================
func update_preview(building: BuildingData, anchor: Vector2i, rotation: int, 
				   result: PlacementLogic.PlacementResult):
	## 如果预览被禁用，直接返回
	if not _is_preview_active:
		return
	
	## 保存结果供show()恢复使用
	_last_valid_result = result
	_current_building = building
	
	var layout = building.get_rotated_layout(rotation)
	var is_valid = result.success
	
	## 更新每个预览精灵	
	var idx = 0
	for rel_pos in layout.keys():
		if idx >= _preview_sprites.size():
			break  ## 预览池不足，扩展或忽略
		
		var sprite = _preview_sprites[idx]
		var world_pos = anchor + rel_pos
		var atlas_coord = layout[rel_pos]
		
		sprite.global_position = grid_system.grid_to_world(world_pos)
		sprite.modulate = PREVIEW_VALID if is_valid else PREVIEW_INVALID
		sprite.visible = true
		
		_set_preview_texture(sprite, atlas_coord)
		idx += 1
	
	## 隐藏多余的预览
	for i in range(idx, _preview_sprites.size()):
		_preview_sprites[i].visible = false


## ============================================
## 设置预览精灵的纹理（从图集获取）
## ============================================
func _set_preview_texture(sprite: Sprite2D, atlas_coord: Vector2i):
	"""从TileSet获取纹理设置给预览精灵"""
	if tile_map.tile_set == null:
		print("PlacementView: tileset是空")
		return
	
	if source is TileSetAtlasSource:
		var atlas_source = source as TileSetAtlasSource
		var region = atlas_source.get_tile_texture_region(atlas_coord)
		
		var atlas_tex = AtlasTexture.new()
		atlas_tex.atlas = atlas_source.texture
		atlas_tex.region = region
		sprite.texture = atlas_tex


## ============================================
## 隐藏所有预览
## ============================================
func hide_preview():
	_is_preview_active = false
	for sprite in _preview_sprites:
		sprite.visible = false


## ============================================
## 显示预览（恢复之前的状态）
## ============================================
func show_preview():
	## 重新激活预览显示（如果当前有选中的建筑）
	if _current_building != null:
		_is_preview_active = true
	else:
		## 如果没有选中建筑，显示一个默认的选中框
		_show_default_cursor()


## ============================================
## 显示默认的鼠标光标（无建筑选中时）
## ============================================
func _show_default_cursor():
	## 只使用第一个精灵显示一个半透明的框
	if _preview_sprites.size() > 0:
		var sprite = _preview_sprites[0]
		
		## 创建一个简单的框
		if sprite.texture == null:
			var img = Image.create(64, 64, false, Image.FORMAT_RGBA8)
			img.fill(Color(1, 1, 1, 0.2))  ## 半透明白色
			sprite.texture = ImageTexture.create_from_image(img)
		
		sprite.modulate = Color(1, 1, 1, 0.3)
		sprite.visible = true
		
		## 隐藏其他预览
		for i in range(1, _preview_sprites.size()):
			_preview_sprites[i].visible = false


## ============================================
## 显示放置错误提示
## ============================================
func show_placement_error(error_msg: String):
	push_warning("放置失败: ", error_msg)


## ============================================
## 播放放置特效
## ============================================
func play_placement_effect(grid_pos: Vector2i):
	var world_pos = grid_system.grid_to_world(grid_pos) + Vector2(grid_system.grid_size) / 2
	## TODO: 实例化粒子效果
	print("播放特效 at ", world_pos)
