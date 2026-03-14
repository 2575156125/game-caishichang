class_name MinerComponent
extends BuildingComponent

@export var production_interval: float = 1.0  # 生产间隔（秒）
@export var production_amount: int = 1        # 每次生产数量
@export var mineral_type: String = "mineral"  # 矿物类型

var accumulated_time: float = 0.0
@export var total_produced: int = 0
var storage_capacity: int = 100  # 内部存储上限
var current_storage: int = 0

@onready var timer: Timer

func setup():
	building_name = "Miner"
	
	# 创建定时器
	timer = Timer.new()
	timer.wait_time = production_interval
	timer.timeout.connect(_on_production_tick)
	timer.autostart = true
	add_child(timer)
	
	print("Miner initialized at position: ", grid_position)

func _process(delta: float):
	if not is_active:
		return
	
	update(delta)

func update(delta: float):
	# 可以在这里添加动画、粒子效果等
	pass

func _on_production_tick():
	if not is_active:
		return
	
	# 检查存储空间
	if current_storage >= storage_capacity:
		print("Miner at ", grid_position, " is full!")
		return
	
	# 生产矿物
	var actual_production = min(production_amount, storage_capacity - current_storage)
	current_storage += actual_production
	total_produced += actual_production
	
	emit_signal("resource_produced", mineral_type, actual_production)
	
	print("Miner produced: +", actual_production, " ", mineral_type, 
		  " (Total stored: ", current_storage, "/", storage_capacity, ")")

# 收集矿物（由玩家或运输系统调用）
func collect_minerals(amount: int = -1) -> int:
	var collect_amount = amount if amount > 0 else current_storage
	collect_amount = min(collect_amount, current_storage)
	
	current_storage -= collect_amount
	print("Collected ", collect_amount, " minerals from Miner at ", grid_position)
	
	return collect_amount

# 获取当前状态
func get_status() -> Dictionary:
	return {
		"type": "miner",
		"position": grid_position,
		"storage": current_storage,
		"capacity": storage_capacity,
		"total_produced": total_produced,
		"is_active": is_active,
		"efficiency": 1.0  # 可以添加效率倍率
	}

func get_save_data() -> Dictionary:
	var data = super.get_save_data()
	data.merge({
		"component_type": "miner",
		"current_storage": current_storage,
		"total_produced": total_produced,
		"accumulated_time": accumulated_time
	})
	return data

func load_save_data(data: Dictionary):
	super.load_save_data(data)
	current_storage = data.get("current_storage", 0)
	total_produced = data.get("total_produced", 0)
	accumulated_time = data.get("accumulated_time", 0.0)
