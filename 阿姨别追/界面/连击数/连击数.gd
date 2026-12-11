extends Control
## 连击数 —— 屏幕上方居中的 COMBO 计数，纯代码画，不加载任何图。
##
## 【它是什么】只认一个数字：关卡调 `设连击(n)`。它不认识怪、不认识关卡、不知道
## 为什么断连；「多久没打中就断」也是关卡那边算的（`第一关.gd` 的 `连击保持`）。
##
## 【显示规则】
##   · 2 连以下不显示（打一下就冒数字太吵）；
##   · 10 连开始数字转暖橙色，连得越多越显眼；
##   · 每加一下数字「弹」一下（放大 30% 再收回），打击感全靠这个；
##   · 断连时淡出，不是「啪」地消失。
##
## 【放在哪】铺满屏幕的 Control，套在 CanvasLayer 里用（关卡 `_建界面()`），
## 文字位置按 `size` 算 —— 窗口多大都居中在顶部。

const 字体 := preload("res://素材/字体/ZCOOLKuaiLe.ttf")

## 数字字号 / 小字号（像素）。**必须是整数**：`draw_string` / `get_ascent` 只收 int，
## 传 float 会在运行时直接报参数类型错。
const 数字号 := 58
const 小字号 := 22
## 离屏幕上边的距离。
const 顶距 := 40.0

const 白 := Color(1.00, 0.96, 0.86)
const 描 := Color(0.09, 0.06, 0.05)
## 10 连以上换成这个暖色，越连越热。
const 热 := Color(1.00, 0.62, 0.16)

## 每加一下弹多久（秒）。这段时间数字从 1.3 倍缩回 1.0 倍。
const 弹时 := 0.13
## 淡入淡出多快（每秒变化量）。1.0 ⇒ 约 0.17 秒淡完。
const 淡速 := 6.0

var _连击 := 0
var _弹 := 0.0
## 显示强度 0~1。连击够数就往 1 走，断连往 0 走。
var _显 := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_跟视口)


func _跟视口() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _process(delta: float) -> void:
	var 变 := false
	if _弹 > 0.0:
		_弹 = maxf(_弹 - delta, 0.0)
		变 = true
	var 目标 := 1.0 if _连击 >= 2 else 0.0
	if not is_equal_approx(_显, 目标):
		_显 = move_toward(_显, 目标, 淡速 * delta)
		变 = true
	if 变:
		queue_redraw()


## 关卡每次打中东西调一次（打中几只就调几次）。
## 归零 = 断连（换关 / 受伤 / 太久没打中都由关卡决定，这里只负责显示）。
func 设连击(n: int) -> void:
	if n > _连击:
		_弹 = 弹时
	_连击 = maxi(n, 0)
	queue_redraw()


func 取连击() -> int:
	return _连击


func _draw() -> void:
	if _显 <= 0.01 or _连击 < 1:
		return
	var 屏宽 := size.x if size.x > 100.0 else 1280.0
	# 弹：刚打中时 1.3 倍，缩回 1.0。
	var 倍 := 1.0 + 0.30 * (_弹 / 弹时)
	var 字号 := int(round(float(数字号) * 倍))
	var 色 := 白 if _连击 < 10 else 热
	var 主色 := Color(色.r, 色.g, 色.b, _显)
	var 描色 := Color(描.r, 描.g, 描.b, _显 * 0.9)

	var 基线 := 顶距 + 字体.get_ascent(字号)
	_描字(str(_连击), 屏宽, 基线, 字号, 主色, 描色)
	_描字("COMBO", 屏宽, 基线 + float(小字号) + 2.0, 小字号,
		Color(主色.r, 主色.g, 主色.b, _显 * 0.72), 描色)


## 居中画一行字，先画一圈深色描边再压本体（没有描边在亮背景上会糊掉）。
func _描字(文本: String, 屏宽: float, 基线: float, 字号: int, 色: Color, 描色: Color) -> void:
	var 偏 := maxf(1.5, float(字号) * 0.045)
	for d in [Vector2(-偏, 0), Vector2(偏, 0), Vector2(0, -偏), Vector2(0, 偏)]:
		draw_string(字体, Vector2(0.0, 基线) + d, 文本,
			HORIZONTAL_ALIGNMENT_CENTER, 屏宽, 字号, 描色)
	draw_string(字体, Vector2(0.0, 基线), 文本,
		HORIZONTAL_ALIGNMENT_CENTER, 屏宽, 字号, 色)
