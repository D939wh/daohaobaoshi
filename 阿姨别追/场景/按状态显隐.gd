@tool
extends CanvasItem
## 按状态显隐 —— 挂在**装饰件**上，让它自己听场景状态、自己决定露不露脸。
##
## 【为什么 extends CanvasItem 而不是 Node2D】它要能挂到任何画得出东西的节点上：
##   Polygon2D / Sprite2D / Line2D / Label 都是 CanvasItem，但 Label 不是 Node2D。
##   基类选窄了，脚本就挂不上去。
##
## 【为什么导出名全是英文】`.tscn` 里赋值**只认英文导出名** —— 中文名导出属性在场景文件里
##   赋值会**静默失效**（不报错，值就是没进去）。判定区那边已经踩过一次，这里照规矩办。
##   给主人看的中文说明写在每个变量上面。
##
## 【它不懂游戏】只认「白天 / 黑夜 / 和平 / 战争」四个词和它们的组合，不认识黑板、窗户、担架。

## 什么时候露脸。空 = 一直露。可选："白天" / "黑夜" / "和平" / "战争" /
## "白天和平" / "黑夜和平" / "白天战争" / "黑夜战争"
@export var only_in: String = ""

## 显隐方式：
##   "visible"     → 到点就 visible（硬切，适合整块消失的物件）
##   "transparent" → 不隐藏，只改透明度（适合要留个影子的东西）
##   "fade"        → 平时几乎看不见、到点变清楚（**黑板第二层字就是这种**）
@export_enum("visible", "transparent", "fade") var mode: String = "visible"

## 「fade」在**不满足条件**时的透明度。0 = 完全看不见，0.05 = 留一点点影子
@export_range(0.0, 1.0, 0.01) var fade_alpha: float = 0.05

## 渐变时长（秒）。0 = 硬切
@export var fade_time: float = 0.6

var _根: Node = null


func _ready() -> void:
	# 编辑器里什么都不做（不连接、不跑逻辑），只保持原样给人摆位置
	if Engine.is_editor_hint():
		return
	_根 = owner if owner != null else get_parent()
	if _根 == null or not _根.has_signal("状态已切换"):
		push_warning("[按状态显隐] 挂在了没有「状态已切换」信号的场景里：%s" % get_path())
		return
	_根.状态已切换.connect(_状态变了)
	_应用(false)     # 开局先对一次，别等到第一次切换才生效


func _状态变了(_时间: String, _记忆: String) -> void:
	_应用(true)


func _应用(带动画: bool) -> void:
	var 该露 := _匹配()
	if mode == "visible":
		visible = 该露
		modulate.a = 1.0
		return
	var 目标透明 := 1.0
	if mode == "fade":
		目标透明 = 1.0 if 该露 else fade_alpha
	else:  # transparent
		目标透明 = 1.0 if 该露 else 0.0
	if not 带动画 or fade_time <= 0.0:
		modulate.a = 目标透明
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 目标透明, fade_time)


func _匹配() -> bool:
	if only_in.strip_edges() == "":
		return true
	var t := str(_根.get("时间"))
	var m := str(_根.get("记忆"))
	match only_in:
		"白天": return t == "白天"
		"黑夜": return t == "黑夜"
		"和平": return m == "和平"
		"战争": return m == "战争"
		_: return only_in == t + m
