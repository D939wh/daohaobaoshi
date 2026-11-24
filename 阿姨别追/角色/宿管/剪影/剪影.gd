extends Node2D
## 剪影 —— 走廊尽头**走过去但不追你**的那个人。只在剧情里演，不参与 AI、不会被束缚、打不到人。
##
## 【为什么不用宿管本体】S4 那段要的是「她还没看见你」：一个走过去的人影。
##   真正的宿管一出场就会开视锥、会追、会打 —— 那是 S5 的事。
##   两件事分开：**路过用剪影（演出），追人用宿管（AI）**。
##
## 【谁调它】剧情表里一条 `喊物件 → 剪影.演()`。它不认识剧情，只认「演一次」。
##
## 【导出名全英文】`.tscn` 里赋值只认英文导出名，中文名会静默失效（不报错、值不进）。

## 从多远的地方进场（像素，相对于节点摆的位置；正数 = 从右边来）
@export var start_offset: float = 240.0
## 走到哪（负数 = 往左走）—— 走到头的方向就是「她去了哪」
@export var end_offset: float = -420.0
## 走完用多久（秒）
@export var walk_time: float = 3.2
## 走的时候多亮（0~1）。剪影别太亮，否则抢戏
@export_range(0.0, 1.0, 0.01) var walk_alpha: float = 0.85

@onready var 图: Sprite2D = get_node_or_null("Sprite")

var _演过: bool = false


func _ready() -> void:
	visible = false


## 演一次：从起点走到终点，走完自己消失。重复调用无效（判定区也只演一次）。
func 演() -> void:
	if _演过:
		return
	_演过 = true
	if 图 == null:
		push_error("[剪影] 没有 Sprite 子节点，演不了")
		return
	var 基 := position
	visible = true
	position = 基 + Vector2(start_offset, 0.0)
	图.modulate.a = 0.0
	图.flip_h = end_offset < start_offset      # 往左走就翻个面

	# 位移一条、淡入淡出一条
	var 走 := create_tween()
	走.tween_property(self, "position", 基 + Vector2(end_offset, 0.0), walk_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	var 淡 := create_tween()
	淡.tween_property(图, "modulate:a", walk_alpha, 0.6)
	淡.tween_interval(maxf(walk_time - 1.2, 0.1))
	淡.tween_property(图, "modulate:a", 0.0, 0.6)
	淡.tween_callback(func() -> void: visible = false)

	print("[剪影] 路过一次（%.1f 秒）" % walk_time)
