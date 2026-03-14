class_name WorldManager
extends Node2D

# ============================================
# 世界管理器 - 2D TileMap 世界生成系统
# 设计原则：模块化、可扩展、数据驱动
# ============================================

# ------------------- 导出变量 -------------------
@export_group("世界基础配置")
## 世界尺寸（以瓦片为单位）
@export var world_size: Vector2i = Vector2i(128, 128)
## 随机种子（0表示随机生成）
@export var generation_seed: int = 0
## 是否使用随机种子
@export var use_random_seed: bool = true

@export_group("层级配置")
## 地形层（最底层）
@export var terrain_layer_path: NodePath = "TerrainLayer"
## 植被层（中间层）
@export var ore_layer_path: NodePath = "OreLayer"
## 建筑层（最上层）
@export var structure_layer_path: NodePath = "StructureLayer"

# ------------------- 节点引用 -------------------
## 地形层：基础地面（草地、沙地、泥土等）
var terrain_layer: TileMapLayer
## 植被层：植物、树木等
var ore_layer: TileMapLayer
## 建筑层：建筑、道路、装饰物等
var structure_layer: TileMapLayer

# ------------------- 核心系统 -------------------
## 世界数据缓存：存储生成后的世界数据，便于存档/读档
var world_data: Dictionary = {}
## 随机数生成器，确保可重复的世界生成
var rng: RandomNumberGenerator
## 生成器注册表：存储所有注册的生成器
var generators: Dictionary = {}
## 图集配置库：管理所有瓦片图集信息
var atlas_library: AtlasLibrary

# ------------------- 生命周期 -------------------
func _ready():
	_initialize_system()
	_register_default_generators()
	generate_world()

## 系统初始化
func _initialize_system():
	# 初始化随机数生成器
	rng = RandomNumberGenerator.new()
	if use_random_seed:
		if generation_seed == 0:
			rng.randomize()
			generation_seed = rng.seed
		else:
			rng.seed = generation_seed
	else:
		rng.seed = generation_seed
	
	# 获取层级节点
	terrain_layer = get_node_or_null(terrain_layer_path)
	ore_layer = get_node_or_null(ore_layer_path)
	structure_layer = get_node_or_null(structure_layer_path)
	
	# 初始化图集库
	atlas_library = AtlasLibrary.new()
	
	print("世界管理器初始化完成 | 种子: ", generation_seed)

# ------------------- 生成器注册系统 -------------------
## 注册生成器（核心扩展点）
## @param generator_id: 生成器唯一标识
## @param generator: 继承自 BaseGenerator 的生成器实例
func register_generator(generator_id: String, generator: BaseGenerator) -> void:
	generator.world_manager = self
	generator.rng = rng
	generator.world_size = world_size
	generators[generator_id] = generator
	print("注册生成器: ", generator_id)

## 注销生成器
func unregister_generator(generator_id: String) -> void:
	if generators.has(generator_id):
		generators.erase(generator_id)

## 获取生成器
func get_generator(generator_id: String) -> BaseGenerator:
	return generators.get(generator_id)

## 注册默认生成器
func _register_default_generators():
	# 地形生成器
	register_generator("terrain", TerrainGenerator.new())
	# 植被生成器
	register_generator("ore", oreGenerator.new())
	# 建筑生成器
	#register_generator("structures", StructureGenerator.new())

# ------------------- 世界生成流程 -------------------
## 主生成入口
func generate_world() -> void:
	print("开始生成世界...")
	var start_time = Time.get_ticks_msec()
	
	# 步骤1：清空所有层级
	_clear_all_layers()
	
	# 步骤2：按优先级顺序执行生成器
	_execute_generators()
	
	# 步骤3：应用数据到 TileMap
	_apply_to_tilemap()
	
	var duration = Time.get_ticks_msec() - start_time
	print("世界生成完成！耗时: ", duration, "ms")

## 清空所有层级
func _clear_all_layers() -> void:
	if terrain_layer: terrain_layer.clear()
	if ore_layer: ore_layer.clear()
	if structure_layer: structure_layer.clear()
	world_data.clear()

## 按优先级执行生成器
func _execute_generators() -> void:
	# 定义执行顺序（优先级）
	var execution_order = ["terrain", "ore"]
	
	for gen_id in execution_order:
		if generators.has(gen_id):
			var generator = generators[gen_id]
			print("执行生成器: ", gen_id)
			var layer_data = generator.generate()
			world_data[gen_id] = layer_data

## 将生成的数据应用到 TileMapLayer
func _apply_to_tilemap() -> void:
	_apply_layer_data("terrain", terrain_layer)
	_apply_layer_data("ore", ore_layer)
	_apply_layer_data("structures", structure_layer)

## 应用单层数据
func _apply_layer_data(data_key: String, layer: TileMapLayer) -> void:
	if not layer or not world_data.has(data_key):
		return
	
	var layer_data = world_data[data_key] as Dictionary
	for pos in layer_data.keys():
		var tile_info = layer_data[pos] as TileInfo
		layer.set_cell(pos, tile_info.atlas_source_id, tile_info.atlas_coord)
		
		# 应用自定义数据（如透明度、旋转等）
		_apply_tile_modifiers(layer, pos, tile_info)

## 应用瓦片修饰符（透明度、旋转、自定义数据）
func _apply_tile_modifiers(layer: TileMapLayer, pos: Vector2i, tile_info: TileInfo) -> void:
	var tile_data = layer.get_cell_tile_data(pos)
	if not tile_data:
		return
	
	# 应用透明度
	if tile_info.modulate != Color.WHITE:
		tile_data.modulate = tile_info.modulate
	
	# 应用旋转（如果需要）
	if tile_info.flip_h:
		tile_data.flip_h = true
	if tile_info.flip_v:
		tile_data.flip_v = true

# ------------------- 公共API -------------------
## 重新生成世界
func regenerate() -> void:
	if use_random_seed:
		rng.randomize()
		generation_seed = rng.seed
	generate_world()

## 获取指定位置的瓦片信息
func get_tile_info(layer_name: String, pos: Vector2i) -> TileInfo:
	if world_data.has(layer_name):
		var layer_dict = world_data[layer_name]
		return layer_dict.get(pos)
	return null

## 设置指定位置的瓦片（运行时修改）
func set_tile(layer_name: String, pos: Vector2i, tile_info: TileInfo) -> void:
	if world_data.has(layer_name):
		world_data[layer_name][pos] = tile_info
		# 实时更新显示
		var layer = _get_layer_by_name(layer_name)
		if layer:
			layer.set_cell(pos, tile_info.atlas_source_id, tile_info.atlas_coord)

## 根据名称获取层级
func _get_layer_by_name(name: String) -> TileMapLayer:
	match name:
		"terrain": return terrain_layer
		"ore": return ore_layer
		"structures": return structure_layer
		_: return null

## 保存世界数据（可用于存档）
func serialize_world() -> Dictionary:
	return {
		"seed": generation_seed,
		"size": world_size,
		"data": world_data.duplicate(true)
	}

## 加载世界数据
func deserialize_world(data: Dictionary) -> void:
	generation_seed = data.get("seed", 0)
	world_size = data.get("size", Vector2i(256, 256))
	world_data = data.get("data", {}).duplicate(true)
	_apply_to_tilemap()

# ============================================
# 图集库 - 管理所有瓦片图集配置
# ============================================
class AtlasLibrary:
	var atlases: Dictionary = {}
	
	func _init():
		_register_default_atlases()
	
	## 注册默认图集配置
	func _register_default_atlases():
		# 地形图集 (ID: 1)
		register_atlas("terrain", 1, {
			"oil": Vector2i(0, 0),
			"dirt": Vector2i(1, 0),
			"lime": Vector2i(2, 0),
			"stone": Vector2i(3, 0),
		})
		
		# 矿物图集 (ID: 2)
		register_atlas("ore", 2, {
			"coal": Vector2i(1, 0),
			"iron": Vector2i(3, 0),
			"copper": Vector2i(5, 0),
		})
		
		# 建筑图集 (ID: 3)
		register_atlas("structures", 3, {
		})
	
	## 注册图集
	func register_atlas(atlas_name: String, source_id: int, tiles: Dictionary) -> void:
		atlases[atlas_name] = {
			"source_id": source_id,
			"tiles": tiles
		}
	
	## 获取瓦片信息
	func get_tile(atlas_name: String, tile_name: String) -> Dictionary:
		if atlases.has(atlas_name):
			var atlas = atlases[atlas_name]
			var tiles = atlas.tiles
			if tiles.has(tile_name):
				return {
					"source_id": atlas.source_id,
					"coord": tiles[tile_name]
				}
		return {}

# ============================================
# 瓦片信息数据类
# ============================================
class TileInfo:
	var atlas_source_id: int
	var atlas_coord: Vector2i
	var modulate: Color = Color.WHITE
	var flip_h: bool = false
	var flip_v: bool = false
	var custom_data: Dictionary = {}
	
	func _init(source_id: int, coord: Vector2i):
		atlas_source_id = source_id
		atlas_coord = coord

# ============================================
# 基础生成器类 - 所有生成器的基类
# 使用继承此类来创建自定义生成器
# ============================================
class BaseGenerator:
	var world_manager: WorldManager      # 所属世界管理器
	var rng: RandomNumberGenerator       # 随机数生成器
	var world_size: Vector2i             # 世界尺寸
	
	## 核心生成方法 - 子类必须重写
	## @return Dictionary[Vector2i, TileInfo] 生成的瓦片数据
	func generate() -> Dictionary:
		push_error("BaseGenerator.generate() 必须被重写！")
		return {}
	
	## 辅助方法：检查位置是否有效
	func is_valid_pos(pos: Vector2i) -> bool:
		return pos.x >= 0 and pos.x < world_size.x and pos.y >= 0 and pos.y < world_size.y
	
	## 辅助方法：获取随机位置
	func get_random_pos() -> Vector2i:
		return Vector2i(rng.randi() % world_size.x, rng.randi() % world_size.y)
	
	## 辅助方法：计算距离
	func distance_squared(a: Vector2i, b: Vector2i) -> int:
		var dx = a.x - b.x
		var dy = a.y - b.y
		return dx * dx + dy * dy

# ============================================
# 地形生成器 - 示例实现
# ============================================
class TerrainGenerator extends BaseGenerator:

	# 地形类型配置
	var terrain_types: Array[Dictionary] = [
		{"name": "oil", "weight": 50, "cluster_size": 15, "cluster_density": 0.8},
		{"name": "dirt", "weight": 20, "cluster_size": 8, "cluster_density": 0.6},
		{"name": "lime", "weight": 15, "cluster_size": 12, "cluster_density": 0.5},
		{"name": "stone", "weight": 15, "cluster_size": 12, "cluster_density": 0.5},
	]
	
	func generate() -> Dictionary:
		var result: Dictionary = {}
		var atlas_lib = world_manager.atlas_library
		
		# 使用集群算法生成各种地形
		for terrain in terrain_types:
			_generate_clusters(result, terrain, atlas_lib)
		
		# 填充空白区域为默认地形
		_fill_empty(result, "stone", atlas_lib)
		
		return result
	
	## 生成集群
	func _generate_clusters(result: Dictionary, terrain: Dictionary, atlas_lib: AtlasLibrary) -> void:
		var cluster_size = terrain.cluster_size
		var density = terrain.cluster_density
		var tile_name = terrain.name
		
		# 根据权重计算集群数量
		var total_weight = 0
		for t in terrain_types:
			total_weight += t.weight
		
		var area = world_size.x * world_size.y
		var cluster_count = int(area * terrain.weight / total_weight / (PI * cluster_size * cluster_size))
		cluster_count = max(cluster_count, 1)
		
		# 获取瓦片信息
		var tile_info = atlas_lib.get_tile("terrain", tile_name)
		if tile_info.is_empty():
			return
		
		# 生成每个集群
		for i in range(cluster_count):
			var center = get_random_pos()
			
			# 在集群范围内生成瓦片
			for dx in range(-cluster_size, cluster_size + 1):
				for dy in range(-cluster_size, cluster_size + 1):
					var dist = sqrt(dx * dx + dy * dy)
					if dist > cluster_size:
						continue
					
					# 距离中心越近概率越高（圆形渐变）
					var probability = (1.0 - dist / cluster_size) * density
					
					var pos = center + Vector2i(dx, dy)
					if is_valid_pos(pos) and rng.randf() < probability and not result.has(pos):
						var tile = TileInfo.new(tile_info.source_id, tile_info.coord)
						result[pos] = tile
	
	## 填充空白区域
	func _fill_empty(result: Dictionary, default_type: String, atlas_lib: AtlasLibrary) -> void:
		var tile_info = atlas_lib.get_tile("terrain", default_type)
		
		for x in range(world_size.x):
			for y in range(world_size.y):
				var pos = Vector2i(x, y)
				if not result.has(pos):
					result[pos] = TileInfo.new(tile_info.source_id, tile_info.coord)

# ============================================
# 植被生成器 - 示例实现
# ============================================
class oreGenerator extends BaseGenerator:

	var ore_types: Array[Dictionary] = [
		{"name": "coal", "cluster_size": 8, "density": 0.4, "terrain_requirement": ["stone"]},
		{"name": "iron", "cluster_size": 5, "density": 0.6, "terrain_requirement": ["stone"]},
		{"name": "copper", "cluster_size": 3, "density": 0.3, "terrain_requirement": ["stone"]}
	]
	
	func generate() -> Dictionary:
		var result: Dictionary = {}
		var atlas_lib = world_manager.atlas_library
		
		# 获取地形数据作为生成依据
		var terrain_data = world_manager.world_data.get("terrain", {})
		
		for veg in ore_types:
			_generate_ore_clusters(result, veg, terrain_data, atlas_lib)
		
		return result
	
	## 生成植被集群（考虑地形限制）
	func _generate_ore_clusters(result: Dictionary, veg: Dictionary, 
			terrain_data: Dictionary, atlas_lib: AtlasLibrary) -> void:
		
		var cluster_size = veg.cluster_size
		var density = veg.density
		var allowed_terrains = veg.terrain_requirement
		
		# 估算集群数量
		var area = world_size.x * world_size.y
		var cluster_count = int(area * density / 100)  # 植被密度较低
			
		var tile_info = atlas_lib.get_tile("ore", veg.name)
		if tile_info.is_empty():
			return
		
		for i in range(cluster_count):
			var center = get_random_pos()
			
			for dx in range(-cluster_size, cluster_size + 1):
				for dy in range(-cluster_size, cluster_size + 1):
					var dist = sqrt(dx * dx + dy * dy)
					if dist > cluster_size:
						continue
					
					var pos = center + Vector2i(dx, dy)
					if not is_valid_pos(pos) or result.has(pos):
						continue
					
					# 检查地形是否允许
					if not _is_valid_terrain(pos, terrain_data, allowed_terrains):
						continue
					var probability = (1.0 - dist / cluster_size) * density  # 距离衰减概率
					if rng.randf() < probability:  # 概率判断
						var tile = TileInfo.new(tile_info.source_id, tile_info.coord)
						result[pos] = tile

	
	## 检查指定位置的地形是否适合（简化版 - 直接检查是否为stone）
	func _is_valid_terrain(pos: Vector2i, terrain_data: Dictionary, 
			allowed: Array) -> bool:
		
		if not terrain_data.has(pos):
			return false
		
		var tile_info = terrain_data[pos] as TileInfo
		if not tile_info:
			return false
		
		# stone 的图集坐标是 Vector2i(3, 0)
		var stone_coord = Vector2i(3, 0)
		
		# 如果 allowed 包含 "stone"，则检查坐标是否匹配
		if "stone" in allowed:
			var is_stone = tile_info.atlas_coord == stone_coord
			return is_stone
		
		return false

# ============================================
# 建筑生成器 - 示例实现
# ============================================
class StructureGenerator extends BaseGenerator:
	func generate() -> Dictionary:
		var result: Dictionary = {}
		var atlas_lib = world_manager.atlas_library
		
		# 示例：生成一条道路
		_generate_road(result, atlas_lib)
		
		# 示例：生成几座房子
		_generate_houses(result, atlas_lib, 5)
		
		return result
	
	## 生成道路（使用随机游走算法）
	func _generate_road(result: Dictionary, atlas_lib: AtlasLibrary) -> void:
		var tile_info = atlas_lib.get_tile("structures", "road")
		if tile_info.is_empty():
			return
		
		var current_pos = Vector2i(world_size.x / 2, 0)  # 从顶部中间开始
		var target_y = world_size.y
		
		while current_pos.y < target_y:
			if is_valid_pos(current_pos):
				var tile = TileInfo.new(tile_info.source_id, tile_info.coord)
				result[current_pos] = tile
			
			# 随机游走：主要向下，偶尔左右
			current_pos.y += 1
			var rand = rng.randf()
			if rand < 0.2 and current_pos.x > 0:
				current_pos.x -= 1  # 向左
			elif rand > 0.8 and current_pos.x < world_size.x - 1:
				current_pos.x += 1  # 向右
	
	## 生成房屋
	func _generate_houses(result: Dictionary, atlas_lib: AtlasLibrary, count: int) -> void:
		var tile_info = atlas_lib.get_tile("structures", "house")
		if tile_info.is_empty():
			return
		
		for i in range(count):
			var pos = get_random_pos()
			
			# 确保不与其他建筑重叠
			if result.has(pos):
				continue
			
			var tile = TileInfo.new(tile_info.source_id, tile_info.coord)
			result[pos] = tile
