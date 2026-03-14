# systems/EventBus.gd
extends Node

## ============================================
## 全局事件总线 - 用于跨系统解耦通信
## 各个系统不直接调用，而是通过信号广播
## ============================================

## ============================================
## 建筑相关信号
## ============================================

## 建筑放置成功时发射
## 参数：建筑实例ID、建筑名称、放置的锚点位置（左下角格子）
## 用途：播放音效、扣除资源、更新统计、保存存档
signal building_placed(building_id: int, building_name: String, position: Array[Vector2i])

## 建筑移除成功时发射
## 参数：被移除的建筑实例ID
## 用途：返还资源、更新统计、播放拆除音效
signal building_removed(building_id: int)

## 玩家选中建筑类型时发射（还没放，只是选了）
## 参数：选中的建筑数据（BuildingData资源）
## 用途：UI显示建筑信息、更新选中高亮、显示建造成本
signal building_selected(building_data: BuildingData)

## ============================================
## 资源相关信号
## ============================================

## 资源数量变化时发射
## 参数：新的资源数量字典 {资源名: 数量}
## 用途：更新UI显示、检查是否能建造、触发资源不足提示
signal resources_changed(new_amounts: Dictionary)

## ============================================
## 游戏状态信号
## ============================================

## 游戏状态切换时发射
## 参数：新的状态字符串（如"playing", "paused", "building_menu"）
## 用途：暂停/恢复游戏、切换UI界面、保存/加载
signal game_state_changed(new_state: String)

## 建筑生产资源时发射
## 参数：建筑实例ID、资源类型、生产数量
## 用途：更新资源管理器、显示生产特效、统计产量
signal building_resource_produced(building_id: int, resource_type: String, amount: int)

## 建筑存储变化时发射（如Miner内部存储）
## 参数：建筑实例ID、存储类型、当前数量、容量
## 用途：显示存储进度条、提示存储已满
signal building_storage_changed(building_id: int, storage_type: String, current: int, capacity: int)
