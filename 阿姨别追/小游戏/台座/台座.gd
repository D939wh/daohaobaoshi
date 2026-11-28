extends Area2D
## 台座 —— 小游戏里「到位」的判定点。
##
## 【怎么算到位】箱子压上来算（可搬运箱子、推箱都算）；只有 `allow_player`
## 打开时，玩家自己站上去也算一个。箱子被扛在手上时不算 —— 得真放下。
##
## 【亮了以后干什么】同一组台座全部到位，就按编号去解锁那扇门。
## 门自己的 `被解锁()` 已经管了「弹开 + 记进对局账本 + 发声」，
## 这里不再造一套开门逻辑 —— 台座和门只靠一个编号对上。
##
## 【为什么不写在门里】门不该知道「要几个箱子、箱子长什么样」；
## 台座也不该知道门往哪边开。两边各管一件事，地图里拿编号把它们接起来。

const 规则 := preload("res://数据/通用规则.gd")
const 声音表 := preload("res://数据/声音表.gd")

## 同一张图里组名相同的台座，要一起亮，门才开。
@export var group_id: String = "A"
## 全组亮了以后解锁哪扇门（门的编号）。
@export var linked_door: String = ""
## 允许玩家自己站上去算一个。默认关：教学关只认箱子。
@export var allow_player: bool = false

const 暗色 := Color(0.86, 0.62, 0.24, 1.0)
const 亮色 := Color(0.42, 1.0, 0.58, 1.0)

var 已占: bool = false
var _已开: bool = false
var _秒: float = 0.0
var _亮度: float = 0.0
## 形状查询用的缓存（每帧查「这一刻谁压在我身上」，不 new 新对象）
var _形 := RectangleShape2D.new()
var _参 := PhysicsShapeQueryParameters2D.new()

@onready var _面: Polygon2D = $面
@onready var _光: Polygon2D = $光
@onready var _人形: Sprite2D = $人形
@onready var _碰撞: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 规则.层_交互物 | 规则.场上有个人
	add_to_group("台座")
	_人形.visible = allow_player
	_形.size = (_碰撞.shape as RectangleShape2D).size
	_参.shape = _形
	_参.collision_mask = 规则.层_交互物 | 规则.场上有个人


func _process(delta: float) -> void:
	_秒 += delta
	_亮度 = move_toward(_亮度, 1.0 if 已占 else 0.0, delta * 4.0)
	_面.color = 暗色.lerp(亮色, _亮度)
	_光.modulate.a = 0.07 + 0.17 * _亮度
	if not 已占:
		_光.modulate.a += 0.035 * (0.5 + 0.5 * sin(_秒 * 2.2))
	if _人形.visible and not 已占:
		_人形.position.y = -70.0 + sin(_秒 * 2.0) * 4.0


func _physics_process(_delta: float) -> void:
	var 现在 := _检查()
	if 现在 == 已占:
		return
	已占 = 现在
	if 已占:
		Events.发声(global_position, 声音表.档_较大, 声音表.来源_丢物)
	_查全组()


## 这一处现在算不算「到位」。
func _检查() -> bool:
	if _已开:
		return true
	for 区 in get_overlapping_areas():
		if 区.is_in_group("carryable") and not bool(区.get("被扛着")):
			return true
	# 推箱是 StaticBody2D：它被 tween 瞬移过去时，Area2D 自带的 body 重叠列表
	# 不会跟着刷新（实测「空间里明明有、重叠列表里是 0」）。
	# 所以压箱这一路直接问物理空间，和 `推箱._空得下()` 用的是同一套查询。
	_参.transform = _碰撞.global_transform
	for 命中 in get_world_2d().direct_space_state.intersect_shape(_参, 8):
		var 体 = 命中["collider"]
		if 体.is_in_group("pushable"):
			return true
		if allow_player and 体.is_in_group("student"):
			return true
	return false


## 同组全到位 → 解锁那扇门。只开一次。
func _查全组() -> void:
	if _已开 or linked_door == "":
		return
	var 组: Array = []
	for 台 in get_tree().get_nodes_in_group("台座"):
		if not is_instance_valid(台) or not 台.is_inside_tree():
			continue
		if String(台.group_id) == group_id:
			组.append(台)
	if 组.is_empty():
		return
	for 台 in 组:
		if not bool(台.已占):
			return
	# 先全部落「已开」，免得同一帧几个台座一起触发、门被解锁两次
	for 台 in 组:
		台._已开 = true
	var 门 := Director.thing(linked_door)
	if 门 == null:
		push_error("[台座] 组「%s」全到位了，但总管账上找不到门「%s」" % [group_id, linked_door])
		return
	if 门.has_method("被解锁"):
		门.被解锁()
