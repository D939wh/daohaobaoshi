extends Node2D
## 灯组 —— 走廊顶上那一排灯。只做两件事：`灭()` 一盏一盏灭下去，`亮()` 一盏一盏点回来。
##
## 【为什么单独一个脚本】「灯跟着你灭」是一段**演出**，不是时空切换：
##   黑夜要有黑夜的灯，白天也可能被剧情关掉一半。所以灯自己会听剧情（`喊物件`）和状态广播。
##
## 【节点排法】子节点就是灯，从左到右摆，脚本按**子节点顺序**依次灭 ——
##   想改节奏就改下面的 `间隔` / `时长`，想加一盏就往里拖一个 Polygon2D。

## 两盏灯之间隔多久灭（秒）
const 间隔: float = 0.10
## 单盏灯灭下去用多久（秒）
const 时长: float = 0.18
## 灭的时候留多少亮度（0 = 全黑）
const 灭后亮度: float = 0.06

var _灭过: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var 根 := owner if owner != null else get_parent()
	# 黑夜自动全灭、白天自动全亮 —— 状态层各管各的，灯组不认识「战争」是什么
	if 根 != null and 根.has_signal("状态已切换"):
		根.状态已切换.connect(_状态变了)


func _状态变了(时间: String, _记忆: String) -> void:
	if 时间 == "黑夜":
		灭()
	else:
		亮()


## 一盏一盏灭下去（从左到右）。重复调用只灭一次。
func 灭() -> void:
	if _灭过:
		return
	_灭过 = true
	var i := 0
	for 灯 in get_children():
		if not (灯 is Node2D):
			continue
		var 目标 := Color(1.0, 0.90, 0.68, 灭后亮度)
		var tw := create_tween()
		tw.tween_interval(i * 间隔)
		tw.tween_property(灯, "modulate", 目标, 时长)
		i += 1
	print("[灯组] %d 盏灯依次熄灭" % i)


## 一盏一盏亮回来
func 亮() -> void:
	_灭过 = false
	var i := 0
	for 灯 in get_children():
		if not (灯 is Node2D):
			continue
		var 目标 := Color(1.0, 0.90, 0.68, 1.0)
		var tw := create_tween()
		tw.tween_interval(i * 间隔)
		tw.tween_property(灯, "modulate", 目标, 时长)
		i += 1
