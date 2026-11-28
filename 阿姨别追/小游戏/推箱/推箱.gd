extends StaticBody2D
## 推箱 —— 只能推、不能搬的箱子。
##
## 【为什么不复用可搬运箱子】可搬运箱子是 Area2D，扛起来会变成学生的子节点，
## 只认人、不认墙。推箱子要的是「顶到墙就推不动、推过洞口会掉下去」，
## 所以这件做成 StaticBody2D，占「地板层」：玩家撞得到它，它自己也探得到脚下。
##
## 【怎么推】玩家贴着它、按住朝它的方向，它就挪一格（32 像素）。
## 前面一格被墙或别的箱子占了就推不动；推过去脚下没地，它会自己掉下去 ——
## 掉下去不是 bug，是谜题的一部分。
##
## 【掉出地图】`reset_y` 以下自动回出生点，免得一推错整张图就废了。

const 规则 := preload("res://数据/通用规则.gd")
const 声音表 := preload("res://数据/声音表.gd")

## 一格多宽（像素）。和台座对齐。
@export var 格: float = 32.0
## 掉到这个 y 以下就回出生点。0 = 不复活。
@export var reset_y: float = 0.0

const 下落重力 := 900.0
const 最大下落 := 700.0

var _推中: bool = false
var _冷却: float = 0.0
var _起始: Vector2
var _下落: float = 0.0


func _ready() -> void:
	collision_layer = 规则.层_地板 | 规则.层_交互物
	collision_mask = 0
	add_to_group("pushable")
	_起始 = global_position


func _physics_process(delta: float) -> void:
	if reset_y > 0.0 and global_position.y > reset_y:
		_回出生点()
		return
	_落(delta)
	if _推中:
		return
	_冷却 = maxf(_冷却 - delta, 0.0)
	if _冷却 > 0.0:
		return
	var 人 := get_tree().get_first_node_in_group("student") as Node2D
	if 人 == null:
		return
	var 方向 := Input.get_axis("left", "right")
	if absf(方向) < 0.5:
		return
	var 右 := signf(方向)
	# 脚底要差不多齐平：站在箱子顶上不算推
	if absf(人.global_position.y - (global_position.y + 格 * 0.5)) > 12.0:
		return
	var 差 := 人.global_position.x - global_position.x
	# 人得站在要推的反方向那一侧
	if signf(差) != -右 or absf(差) > 格 * 0.95:
		return
	_推(右)


func _推(右: float) -> void:
	var 目标 := global_position + Vector2(格 * 右, 0.0)
	if not _空得下(目标):
		return
	_推中 = true
	var tw := create_tween()
	tw.tween_property(self, "global_position", 目标, 0.14)
	await tw.finished
	_推中 = false
	_冷却 = 0.05
	Events.发声(global_position, 声音表.档_较大, 声音表.来源_丢物)
	if not _有地():
		_下落 = 0.0


## 目标格有没有被地板 / 墙 / 别的箱子占住。
func _空得下(目标: Vector2) -> bool:
	var 形 := RectangleShape2D.new()
	形.size = Vector2(格 - 4.0, 格 - 4.0)
	var 参 := PhysicsShapeQueryParameters2D.new()
	参.shape = 形
	参.transform = Transform2D(0.0, 目标)
	参.collision_mask = 规则.层_地板
	参.exclude = [get_rid()]
	参.collide_with_bodies = true
	return get_world_2d().direct_space_state.intersect_shape(参, 1).is_empty()


func _有地() -> bool:
	return not _探地().is_empty()


func _探地() -> Dictionary:
	var 参 := PhysicsRayQueryParameters2D.create(
		global_position, global_position + Vector2(0.0, 格 * 0.5 + 3.0))
	参.collision_mask = 规则.层_地板
	参.exclude = [get_rid()]
	return get_world_2d().direct_space_state.intersect_ray(参)


func _落(delta: float) -> void:
	var 地 := _探地()
	if 地.is_empty():
		_下落 = minf(_下落 + 下落重力 * delta, 最大下落)
		global_position.y += _下落 * delta
		return
	if _下落 >= 300.0:
		Events.发声(global_position, 声音表.档_较大, 声音表.来源_丢物)
	_下落 = 0.0
	global_position.y = float(地["position"].y) - 格 * 0.5


func _回出生点() -> void:
	global_position = _起始
	_下落 = 0.0
	_推中 = false
	Events.发声(global_position, 声音表.档_很大, 声音表.来源_丢物)
