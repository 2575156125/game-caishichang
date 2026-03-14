class_name FreePlacementSystem
extends Node2D

## ============================================
## 自由放置地块系统 - Free Placement System
## 适用于 Godot 4.x 的 2D TileMap 建筑/编辑系统
## ============================================
"""

 我来详细解析这个自由放置地块系统的实现原理、数据流向和状态变化。

## 一、核心实现原理

### 1. 坐标系统转换

```
屏幕像素坐标 (Mouse Position)
        ↓
    _world_to_grid()  [除法 + 取整]
        ↓
    网格坐标 Grid (Vector2i)  ←→  存储/逻辑层
        ↓
    _grid_to_world()  [乘法]
        ↓
    世界像素坐标 (用于 Sprite 渲染)
```

**关键设计**：所有逻辑运算基于 **Grid 坐标**（整数），渲染基于 **World 坐标**（浮点）。这保证了：
- 地块位置严格对齐网格
- 预览精灵平滑跟随鼠标（但吸附到网格点）

### 2. TileMap 数据模型

```
TileMapLayer 内部数据结构：
{
    (0,0): CellData { atlas_coords=(2,1), alt_tile=0 },    // 草地
    (1,0): CellData { atlas_coords=(3,1), alt_tile=1 },    // 道路（旋转90°）
    (2,1): CellData { atlas_coords=(2,1), alt_tile=0 },    // 另一个草地
    ... // 稀疏存储，只记录有地块的位置
}
```

**注意**：TileMap 使用**字典式稀疏存储**，空位置不占用内存。

---

## 二、运行时数据流向

### 完整交互流程图

```
┌─────────────────────────────────────────────────────────────┐
│                        输入层 (Input)                        │
│  鼠标移动 ──→ _process(delta) ──→ 计算 grid_pos            │
│  鼠标点击 ──→ _input(event) / _handle_*_input()            │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                      逻辑处理层 (Logic)                      │
│  _can_place_at()  ──→  碰撞检测/规则验证                    │
│  _place_tile()    ──→  修改 TileMap 数据                    │
│  _remove_tile()   ──→  删除 TileMap 数据                    │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                      数据存储层 (Data)                       │
│              TileMapLayer.set_cell()/erase_cell()           │
│                      ↓ 内部通知                             │
│              渲染系统更新 Visual Server                     │
└─────────────────────────────────────────────────────────────┘
                              ↓
┌─────────────────────────────────────────────────────────────┐
│                     视觉反馈层 (Visual)                      │
│  _preview_tile (Sprite2D) ──→ 实时跟随鼠标                  │
│  颜色变化：绿色(可放置) / 红色(不可放置)                     │
│  信号发射：tile_placed → 触发音效/粒子                      │
└─────────────────────────────────────────────────────────────┘
```

---

## 三、状态机详解

### 系统状态转换图

```
                    [初始化]
                       │
                       ▼
    ┌────────────────────────────────┐
    │        空闲状态 (IDLE)          │
    │  • 预览显示当前选中地块         │
    │  • 等待用户输入                 │
    └────────────────────────────────┘
           │           │           │
    ┌──────┘           │           └──────┐
    ▼                  ▼                  ▼
[放置中]            [擦除中]            [矩形拖拽]
PLACE_MODE         ERASE_MODE          RECT_DRAG
    │                  │                  │
    ▼                  ▼                  ▼
放置地块/失败      删除地块/失败      计算矩形区域
    │                  │                  │
    └──────────────────┼──────────────────┘
                       ▼
              返回空闲状态
```

### 关键状态变量

| 变量 | 类型 | 作用 | 生命周期 |
|------|------|------|----------|
| `_current_tool` | `ToolMode` | 当前工具模式 | 持久，可切换 |
| `_selected_atlas_coords` | `Vector2i` | 选中地块类型 | 持久，直到重新选择 |
| `_rotation_index` | `int (0-3)` | 旋转状态 | 持久，放置后重置或保持 |
| `_is_dragging` | `bool` | 矩形拖拽中 | 临时，拖拽期间 |
| `_drag_start_pos` | `Vector2i` | 矩形起点 | 临时，拖拽期间 |
| `_last_placed_pos` | `Vector2i` | 上次放置位置 | 临时，防连续放置 |
| `_placement_cooldown` | `float` | 放置冷却 | 临时，逐帧递减 |

---

## 四、具体运行场景分析

### 场景 A：单次放置流程

```
时间轴 ──────────────────────────────────────────────►

t0: 鼠标移动到 (100, 80) 像素
    ↓ _world_to_grid((100,80)) = (6, 5)  // 16x16网格
    ↓ _update_preview((6,5))
    ↓ _preview_tile.global_position = (96, 80)  // 吸附
    ↓ 检查 _can_place_at((6,5)) → true (空位置)
    ↓ _preview_tile.modulate = 绿色

t1: 按下鼠标左键 (place_action)
    ↓ _handle_single_input((6,5))
    ↓ _place_tile((6,5))
        • tile_map.set_cell((6,5), 0, (2,1), 0)
        • 内部：CellData 存入 TileMap 的 cell_map
        • 发射信号 tile_placed.emit((6,5), (2,1))
    ↓ _play_placement_effect((6,5))  // 播放音效

t2: 渲染帧
    ↓ TileMap 内部更新 CanvasItem
    ↓ 在 (96,80) 绘制图集纹理的对应区域
```

**内存变化**：
```
放置前: cell_map = {(0,0): CellData, (1,2): CellData}
放置后: cell_map = {(0,0): CellData, (1,2): CellData, (6,5): CellData}
```

### 场景 B：连续拖拽放置

```
t0: 按下鼠标左键，位置 (0,0)
    ↓ _place_tile((0,0))
    ↓ _last_placed_pos = (0,0)
    ↓ _placement_cooldown = 0.05

t1: 0.01秒后，鼠标移动到 (0,1) [仍在按住]
    ↓ _placement_cooldown = 0.04 > 0
    ↓ 跳过放置（防止过快）

t2: 0.06秒后，鼠标移动到 (0,2)
    ↓ _placement_cooldown = -0.01 ≤ 0
    ↓ grid_pos (0,2) != _last_placed_pos (0,0)
    ↓ _place_tile((0,2))
    ↓ 重置 _placement_cooldown = 0.05
    ↓ 更新 _last_placed_pos = (0,2)
```

**设计意图**：冷却时间防止单帧内多次放置，位置检查防止同一位置重复放置。

### 场景 C：矩形填充模式

```
t0: 按 '4' 键 → _set_tool(RECT_FILL)
    ↓ _is_dragging = false

t1: 点击位置 (2,2)
    ↓ _start_rect_drag((2,2))
    ↓ _is_dragging = true
    ↓ _drag_start_pos = (2,2)

t2: 拖拽到 (5,4)，再次点击
    ↓ _end_rect_drag((5,4))
    ↓ 计算矩形：x∈[2,5], y∈[2,4]
    ↓ 循环 3×3=9 个位置：
        (2,2): 可放置 → set_cell
        (2,3): 可放置 → set_cell
        (2,4): 已有地块 → 跳过
        ...
    ↓ _is_dragging = false
```

---

## 五、数据持久化与序列化

### 保存地图数据

```gdscript
func save_map(filename: String):
    var map_data = {
        "version": "1.0",
        "grid_size": grid_size,
        "tiles": []
    }
    
    # 遍历 TileMap 所有已使用的单元格
    for pos in tile_map.get_used_cells():
        var atlas = tile_map.get_cell_atlas_coords(pos)
        var rot = tile_map.get_cell_alternative_tile(pos)
        map_data.tiles.append({
            "x": pos.x,
            "y": pos.y,
            "atlas_x": atlas.x,
            "atlas_y": atlas.y,
            "rotation": rot
        })
    
    var file = FileAccess.open(filename, FileAccess.WRITE)
    file.store_string(JSON.stringify(map_data))
```

### 加载时的数据流向

```
JSON 文件 ──→ 解析为 Dictionary ──→ 遍历 tiles 数组
                                          ↓
    ┌─────────────────────────────────────┼─────────────────────────────────────┐
    ↓                                     ↓                                     ↓
tile_map.set_cell()                placement_system.place_tile_at()        批量设置
(直接操作，无验证)                   (经过验证逻辑)                          (性能最优)
    ↓                                     ↓                                     ↓
  最快，无信号                      触发信号和特效                           平衡方案
  适合编辑器                          适合游戏运行时                          适合大文件
```

---

## 六、性能优化点分析

| 潜在问题 | 解决方案 | 代码体现 |
|---------|---------|---------|
| 每帧查询 TileMap | 本地缓存 `_last_placed_pos` | 防止同一帧重复检查 |
| 预览纹理重复创建 | 复用 `_preview_tile` Sprite2D | 只更新属性，不重建节点 |
| 矩形填充大量操作 | 单次循环，减少信号发射 | 只发射一次 `tile_placed` |
| 距离检查每帧计算 | 使用 `global_position` 差值 | 简单向量运算 |
| 输入事件冒泡 | `get_viewport().set_input_as_handled()` | 防止穿透到其他 UI |

---

## 七、扩展性设计

```
                    FreePlacementSystem (核心)
                           │
        ┌──────────────────┼──────────────────┐
        ↓                  ↓                  ↓
  TerrainValidator   ResourceManager    UndoRedoManager
  (地形验证规则)      (资源消耗检查)      (撤销重做栈)
        │                  │                  │
   检查高度/坡度      检查材料是否足够      记录操作历史
   检查相邻地块       扣除资源             反向执行
```

这种分层设计让核心系统保持简洁，复杂逻辑通过组合扩展。需要我展开讲解**撤销重做系统**或**网络同步版本**的实现吗？

"""
# 信号定义
signal tile_placed(position: Vector2i, atlas_coords: Vector2i)      ## 地块放置成功时发射
signal tile_removed(position: Vector2i)                             ## 地块移除成功时发射
signal tile_hovered(position: Vector2i)                             ## 鼠标悬停地块时发射
signal selection_changed(atlas_coords: Vector2i)                    ## 选中地块类型改变时发射

# 枚举：当前工具模式
enum ToolMode {
	PLACE,      ## 放置模式
	ERASE,      ## 擦除模式
	PICK,       ## 吸取模式（从地图上选取）
	RECT_FILL,  ## 矩形填充模式
}

# 导出变量 - 可在编辑器中配置
@export_category("TileMap 配置")
@export var tile_map: TileMapLayer           ## 目标 TileMap 节点（必须指定）
@export var tile_set_atlas_source_id: int = 0 ## TileSet 图集源 ID

@export_category("放置配置")
@export var grid_size: Vector2i = Vector2i(64, 64)    ## 网格单元格大小（像素）
@export var preview_alpha: float = 0.5                ## 预览地块透明度
@export var enable_grid_snap: bool = true             ## 是否启用网格吸附
@export var max_placement_distance: float = 5000     ## 最大放置距离（防止太远误操作）

@export_category("输入配置")
@export var place_action: StringName = &"place_tile"   ## 放置动作（需在项目设置中定义）
@export var erase_action: StringName = &"erase_tile"   ## 擦除动作
@export var pick_action: StringName = &"pick_tile"     ## 吸取动作
@export var rotate_action: StringName = &"rotate_tile" ## 旋转动作

# 私有变量
var _current_tool: ToolMode = ToolMode.PLACE          ## 当前工具模式
var _selected_atlas_coords: Vector2i = Vector2i.ZERO  ## 当前选中的图集坐标（地块类型）
var _preview_tile: Sprite2D = null                    ## 预览地块精灵
var _is_dragging: bool = false                        ## 是否正在拖拽
var _drag_start_pos: Vector2i                         ## 拖拽起始位置
var _last_placed_pos: Vector2i = Vector2i(-9999, -9999) ## 上次放置位置（防止连续放置）
var _placement_cooldown: float = 0.0                  ## 放置冷却计时器
var _placement_interval: float = 0.05                 ## 连续放置间隔（秒）
var _rotation_index: int = 0                          ## 当前旋转索引 (0-3, 对应 0,90,180,270度)

# 常量
const PREVIEW_MODULATE_VALID := Color(0.0, 1.0, 0.0, 0.5)    ## 可放置时的预览颜色（绿色）
const PREVIEW_MODULATE_INVALID := Color(1.0, 0.0, 0.0, 0.5)  ## 不可放置时的预览颜色（红色）


func _ready():
	"""
	初始化函数：设置预览精灵和输入处理
	"""
	# 验证必要节点
	if tile_map == null:
		push_error("FreePlacementSystem: 必须指定 TileMap 节点！")
		return
	# 创建预览精灵
	_create_preview_sprite()
	
	# 设置处理输入（即使游戏暂停也能工作）
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	print("自由放置系统已初始化 | 网格大小: ", grid_size)


func _process(delta: float):
	"""
	每帧处理：更新预览位置、处理输入
	"""
	if tile_map == null:
		return
	
	# 更新冷却计时器
	if _placement_cooldown > 0:
		_placement_cooldown -= delta
	
	# 获取鼠标在世界坐标系中的位置
	var mouse_world_pos = get_global_mouse_position()
	
	# 计算网格坐标
	var grid_pos = _world_to_grid(mouse_world_pos)
	
	# 更新预览显示
	_update_preview(grid_pos, mouse_world_pos)
	
	# 处理悬停信号
	_emit_hover_signal(grid_pos)
	
	# 处理持续输入（拖拽放置）
	_handle_continuous_input(grid_pos)
	
	# 处理单次输入
	_handle_single_input(grid_pos)


func _input(event: InputEvent):
	"""
	处理输入事件：工具切换、特殊操作
	"""
	# 数字键 1-4 切换工具
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_1: _set_tool(ToolMode.PLACE)
			KEY_2: _set_tool(ToolMode.ERASE)
			KEY_3: _set_tool(ToolMode.PICK)
			KEY_4: _set_tool(ToolMode.RECT_FILL)
	
	# 旋转操作（R键或配置的旋转动作）
	if event.is_action_pressed(rotate_action) or (event is InputEventKey and event.pressed and event.keycode == KEY_R):
		_rotate_tile()
		get_viewport().set_input_as_handled()


func _create_preview_sprite():
	"""
	创建预览精灵：用于显示即将放置的地块
	"""
	_preview_tile = Sprite2D.new()
	_preview_tile.name = "PreviewTile"
	_preview_tile.modulate = PREVIEW_MODULATE_VALID
	_preview_tile.z_index = 100  # 确保在最上层显示
	_preview_tile.visible = false
	add_child(_preview_tile)


func _update_preview(grid_pos: Vector2i, world_pos: Vector2):
	"""
	更新预览显示：位置、外观、有效性检查
	
	参数:
		grid_pos: 网格坐标
		world_pos: 世界坐标（用于距离检查）
	"""
	# 检查距离限制
	var player_pos = get_parent().global_position if get_parent() is Node2D else global_position
	var distance = world_pos.distance_to(player_pos)
	var is_in_range = distance <= max_placement_distance
	
	# 根据工具模式更新预览
	match _current_tool:
		ToolMode.PLACE, ToolMode.RECT_FILL:
			_update_place_preview(grid_pos, is_in_range)
		
		ToolMode.ERASE:
			_update_erase_preview(grid_pos, is_in_range)
		
		ToolMode.PICK:
			_preview_tile.visible = false
	
	# 更新预览位置（吸附到网格）
	if enable_grid_snap and _preview_tile.visible:
		_preview_tile.global_position = _grid_to_world(grid_pos)


func _update_place_preview(grid_pos: Vector2i, is_in_range: bool):
	"""
	更新放置模式的预览
	
	参数:
		grid_pos: 网格坐标
		is_in_range: 是否在有效范围内
	"""
	# 检查是否可以放置
	var can_place = is_in_range and _can_place_at(grid_pos)
	
	# 设置预览纹理
	if _preview_tile.texture == null or _current_tool == ToolMode.RECT_FILL:
		_set_preview_texture_from_atlas()
	
	# 更新旋转
	_preview_tile.rotation_degrees = _rotation_index * 90
	
	# 设置颜色和可见性
	_preview_tile.modulate = PREVIEW_MODULATE_VALID if can_place else PREVIEW_MODULATE_INVALID
	_preview_tile.visible = true


func _update_erase_preview(grid_pos: Vector2i, is_in_range: bool):
	"""
	更新擦除模式的预览：显示一个红色半透明框
	"""
	var has_tile = tile_map.get_cell_atlas_coords(grid_pos) != Vector2i(-1, -1)
	var can_erase = is_in_range and has_tile
	
	# 如果没有纹理，创建一个简单的矩形
	if _preview_tile.texture == null:
		var img = Image.create(grid_size.x, grid_size.y, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 0, 0, 0.3))
		_preview_tile.texture = ImageTexture.create_from_image(img)
	
	_preview_tile.modulate = Color(1, 0, 0, 0.5) if can_erase else Color(0.5, 0, 0, 0.3)
	_preview_tile.visible = true
	_preview_tile.rotation_degrees = 0


func _set_preview_texture_from_atlas():
	"""
	从 TileSet 图集中获取当前选中地块的纹理
	"""
	if tile_map.tile_set == null:
		return
	
	var source = tile_map.tile_set.get_source(tile_set_atlas_source_id)
	print("具备的图案数量："+str(tile_map.tile_set.get_patterns_count()))
	var tuan=tile_map.tile_set.get_pattern(0)
	print("索引0的图案的大小："+str(tuan.get_size()))
	var tuanSize=tuan.get_size()
	print("图案坐标集："+str(tuan.get_used_cells()))
	for x in tuanSize.x:
		print()
	if source is TileSetAtlasSource:
		var atlas_source = source as TileSetAtlasSource
		var tile_data = atlas_source.get_tile_data(_selected_atlas_coords, _rotation_index)
		if tile_data:
			# 获取纹理区域
			var texture = atlas_source.texture
			var region = atlas_source.get_tile_texture_region(_selected_atlas_coords)
			
			# 创建 AtlasTexture
			var atlas_tex = AtlasTexture.new()
			atlas_tex.atlas = texture
			atlas_tex.region = region
			_preview_tile.texture = atlas_tex
			_preview_tile.centered = false  # 左上角对齐


func _handle_continuous_input(grid_pos: Vector2i):
	"""
	处理持续输入（按住鼠标拖拽）
	"""
	# 放置模式 - 持续按住放置
	if Input.is_action_pressed(place_action) and _current_tool == ToolMode.PLACE:
		if _placement_cooldown <= 0 and grid_pos != _last_placed_pos:
			_place_tile(grid_pos)
			_placement_cooldown = _placement_interval
			_last_placed_pos = grid_pos
	
	# 擦除模式 - 持续按住擦除
	elif Input.is_action_pressed(erase_action) or \
		 (Input.is_action_pressed(place_action) and _current_tool == ToolMode.ERASE):
		if _placement_cooldown <= 0:
			_remove_tile(grid_pos)
			_placement_cooldown = _placement_interval


func _handle_single_input(grid_pos: Vector2i):
	"""
	处理单次点击输入
	"""
	# 放置（单击）
	if Input.is_action_just_pressed(place_action):
		match _current_tool:
			ToolMode.PLACE:
				_place_tile(grid_pos)
			
			ToolMode.RECT_FILL:
				if not _is_dragging:
					_start_rect_drag(grid_pos)
				else:
					_end_rect_drag(grid_pos)
	
	# 擦除（单击或专用擦除键）
	if Input.is_action_just_pressed(erase_action):
		_remove_tile(grid_pos)
	
	# 吸取模式
	if Input.is_action_just_pressed(pick_action) or \
	   (Input.is_action_just_pressed(place_action) and _current_tool == ToolMode.PICK):
		_pick_tile(grid_pos)


func _place_tile(grid_pos: Vector2i) -> bool:
	"""
	在指定位置放置地块
	
	参数:
		grid_pos: 网格坐标
	
	返回:
		是否放置成功
	"""
	# 检查是否可以放置
	if not _can_place_at(grid_pos):
		return false
	
	# 放置地块
	tile_map.set_cell(grid_pos, tile_set_atlas_source_id, _selected_atlas_coords, _rotation_index)
	
	# 发射信号
	tile_placed.emit(grid_pos, _selected_atlas_coords)
	
	# 播放音效/粒子（可选）
	_play_placement_effect(grid_pos)
	
	return true


func _remove_tile(grid_pos: Vector2i) -> bool:
	"""
	移除指定位置的地块
	
	参数:
		grid_pos: 网格坐标
	
	返回:
		是否移除成功
	"""
	# 检查是否有地块可移除
	if tile_map.get_cell_atlas_coords(grid_pos) == Vector2i(-1, -1):
		return false
	
	# 移除地块
	tile_map.erase_cell(grid_pos)
	
	# 发射信号
	tile_removed.emit(grid_pos)
	
	return true


func _pick_tile(grid_pos: Vector2i):
	"""
	吸取模式：从地图上选取地块类型
	
	参数:
		grid_pos: 要吸取的网格坐标
	"""
	var atlas_coords = tile_map.get_cell_atlas_coords(grid_pos)
	if atlas_coords != Vector2i(-1, -1):
		_selected_atlas_coords = atlas_coords
		_rotation_index = tile_map.get_cell_alternative_tile(grid_pos) % 4
		
		# 自动切换回放置模式
		_set_tool(ToolMode.PLACE)
		selection_changed.emit(_selected_atlas_coords)
		
		print("已吸取地块: ", atlas_coords, " 旋转: ", _rotation_index * 90, "°")


func _can_place_at(grid_pos: Vector2i) -> bool:
	"""
	检查是否可以在指定位置放置地块
	
	参数:
		grid_pos: 网格坐标
	
	返回:
		是否可以放置
	"""
	# 检查该位置是否已有地块
	var existing = tile_map.get_cell_atlas_coords(grid_pos)
	if existing != Vector2i(-1, -1):
		return false  # 已有地块，不能叠加
	
	# 可以添加更多检查：如地形限制、资源消耗等
	return true


func _start_rect_drag(start_pos: Vector2i):
	"""
	开始矩形拖拽填充
	"""
	_is_dragging = true
	_drag_start_pos = start_pos
	print("矩形填充: 开始拖拽 at ", start_pos)


func _end_rect_drag(end_pos: Vector2i):
	"""
	结束矩形拖拽，执行填充
	"""
	_is_dragging = false
	
	# 计算矩形范围
	var min_x = mini(_drag_start_pos.x, end_pos.x)
	var max_x = maxi(_drag_start_pos.x, end_pos.x)
	var min_y = mini(_drag_start_pos.y, end_pos.y)
	var max_y = maxi(_drag_start_pos.y, end_pos.y)
	
	# 填充矩形区域
	var placed_count = 0
	for x in range(min_x, max_x + 1):
		for y in range(min_y, max_y + 1):
			var pos = Vector2i(x, y)
			if _can_place_at(pos):
				tile_map.set_cell(pos, tile_set_atlas_source_id, _selected_atlas_coords, _rotation_index)
				placed_count += 1
	
	print("矩形填充完成: 放置了 ", placed_count, " 个地块")
	tile_placed.emit(Vector2i(min_x, min_y), _selected_atlas_coords)  # 信号只发一次


func _rotate_tile():
	"""
	旋转当前选中的地块（90度增量）
	"""
	_rotation_index = (_rotation_index + 1) % 4
	print("地块旋转: ", _rotation_index * 90, "°")


func _set_tool(new_tool: ToolMode):
	"""
	设置当前工具模式
	
	参数:
		new_tool: 新的工具模式
	"""
	_current_tool = new_tool
	_is_dragging = false
	
	var tool_names = ["放置", "擦除", "吸取", "矩形填充"]
	print("工具切换: ", tool_names[new_tool])
	
	# 更新预览
	if _preview_tile:
		_preview_tile.visible = (new_tool != ToolMode.PICK)


func _emit_hover_signal(grid_pos: Vector2i):
	"""
	发射悬停信号（带防抖）
	"""
	# 使用静态变量或类成员来记录上次悬停位置，避免每帧都发射
	# 这里简化处理，实际项目中可能需要更复杂的防抖逻辑
	tile_hovered.emit(grid_pos)


func _world_to_grid(world_pos: Vector2) -> Vector2i:
	"""
	将世界坐标转换为网格坐标
	
	参数:
		world_pos: 世界坐标（像素）
	
	返回:
		网格坐标（单元格索引）
	"""
	if enable_grid_snap:
		return Vector2i(
			floori(world_pos.x / grid_size.x),
			floori(world_pos.y / grid_size.y)
		)
	else:
		# 不吸附时返回鼠标所在的大致网格（用于精确放置）
		return Vector2i(
			roundi(world_pos.x / grid_size.x),
			roundi(world_pos.y / grid_size.y)
		)


func _grid_to_world(grid_pos: Vector2i) -> Vector2:
	"""
	将网格坐标转换为世界坐标（左上角）
	
	参数:
		grid_pos: 网格坐标
	
	返回:
		世界坐标（像素）
	"""
	return Vector2(
		grid_pos.x * grid_size.x,
		grid_pos.y * grid_size.y
	)


func _play_placement_effect(grid_pos: Vector2i):
	"""
	播放放置特效（占位函数，可扩展）
	
	参数:
		grid_pos: 放置位置
	"""
	# 这里可以实例化粒子效果、播放音效等
	# 例如：实例化一个 CPUParticles2D 或 GPUParticles2D
	pass


## ============================================
## 公共 API - 供其他脚本调用
## ============================================

func set_selected_tile(atlas_coords: Vector2i):
	"""
	设置当前选中的地块类型（用于 UI 选择）
	
	参数:
		atlas_coords: TileSet 图集中的坐标
	"""
	_selected_atlas_coords = atlas_coords
	_rotation_index = 0  # 重置旋转
	_set_tool(ToolMode.PLACE)
	selection_changed.emit(atlas_coords)


func get_selected_tile() -> Vector2i:
	"""
	获取当前选中的地块类型
	
	返回:
		图集坐标
	"""
	return _selected_atlas_coords


func set_tool_mode(mode: ToolMode):
	"""
	设置工具模式（外部调用）
	
	参数:
		mode: ToolMode 枚举值
	"""
	_set_tool(mode)


func get_tool_mode() -> ToolMode:
	"""
	获取当前工具模式
	
	返回:
		当前 ToolMode
	"""
	return _current_tool


func clear_preview():
	"""
	清除预览显示（如打开菜单时调用）
	"""
	if _preview_tile:
		_preview_tile.visible = false


func enable_system(enabled: bool):
	"""
	启用/禁用整个放置系统
	
	参数:
		enabled: 是否启用
	"""
	set_process(enabled)
	set_process_input(enabled)
	if not enabled:
		clear_preview()


func get_tile_at(grid_pos: Vector2i) -> Dictionary:
	"""
	获取指定位置的地块信息
	
	参数:
		grid_pos: 网格坐标
	
	返回:
		包含 atlas_coords 和 rotation 的字典，如果没有地块返回空字典
	"""
	var atlas = tile_map.get_cell_atlas_coords(grid_pos)
	if atlas == Vector2i(-1, -1):
		return {}
	
	return {
		"atlas_coords": atlas,
		"rotation": tile_map.get_cell_alternative_tile(grid_pos),
		"grid_position": grid_pos
	}


func place_tile_at(grid_pos: Vector2i, atlas_coords: Vector2i, rotation: int = 0) -> bool:
	"""
	程序化放置地块（不经过预览检查）
	
	参数:
		grid_pos: 网格坐标
		atlas_coords: 图集坐标
		rotation: 旋转索引 (0-3)
	
	返回:
		是否放置成功
	"""
	if tile_map.get_cell_atlas_coords(grid_pos) != Vector2i(-1, -1):
		return false
	
	tile_map.set_cell(grid_pos, tile_set_atlas_source_id, atlas_coords, rotation)
	tile_placed.emit(grid_pos, atlas_coords)
	return true
