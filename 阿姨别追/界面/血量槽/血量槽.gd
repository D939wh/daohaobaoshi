extends Control
## 血量槽 —— 屏幕左下角一排心，一共 5 颗。
##
## 【它是什么】纯代码画的像素心（7×6 格、每格 4 像素），不加载任何图。
## 满心是红色（带左上高光 + 边缘暗边），掉了的心变成暗灰空槽。
## 掉血时那一颗会闪白 0.3 秒再变空 —— 让「掉了哪一颗」看得见。
##
## 【谁改它】只认数字：关卡调 `设上限()` / `设血量()`。
## 本脚本不认识关卡、不认识玩家、也不知道为什么掉血。
##
## 【放在哪】自己是一张铺满屏幕的 Control，套在 CanvasLayer 里用（关卡 `_建血量槽()`），
## 心的位置在 `_draw()` 里按 `size` 算 —— 窗口多大都贴着左下角。

## 心形点阵：1 = 实心。宽 7 格、高 6 格。
const 心图 := [
	[0, 1, 1, 0, 1, 1, 0],
	[1, 1, 1, 1, 1, 1, 1],
	[1, 1, 1, 1, 1, 1, 1],
	[0, 1, 1, 1, 1, 1, 0],
	[0, 0, 1, 1, 1, 0, 0],
	[0, 0, 0, 1, 0, 0, 0],
]
const 列数 := 7
const 格 := 4.0          # 每个点阵格多少像素
const 间距 := 9.0        # 两颗心之间
const 边距 := 26.0       # 离屏幕左边 / 下边

const 满色 := Color(0.88, 0.26, 0.22)
const 满亮 := Color(1.00, 0.62, 0.54)
const 满暗 := Color(0.55, 0.12, 0.10)
const 空色 := Color(0.15, 0.17, 0.21)
const 空边 := Color(0.28, 0.31, 0.37)

## 掉血闪白持续多久（秒）。
const 闪时长 := 0.32

var _上限 := 5
var _血 := 5
## 每一颗的闪白剩余时间。
var _闪: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 自己不靠锚点撑满：真按视口尺寸来，套在 CanvasLayer 里也稳。
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_跟视口)
	_闪.resize(_上限)
	_闪.fill(0.0)


## 窗口尺寸变了：重算铺满（心的位置是按 size 算的）。
func _跟视口() -> void:
	size = get_viewport_rect().size
	queue_redraw()


func _process(delta: float) -> void:
	var 要重画 := false
	for i in _闪.size():
		if _闪[i] > 0.0:
			_闪[i] = maxf(_闪[i] - delta, 0.0)
			要重画 = true
	if 要重画:
		queue_redraw()


## 一共几颗（默认 5）。改上限会重置闪白。
func 设上限(n: int) -> void:
	_上限 = maxi(n, 1)
	_闪.resize(_上限)
	_闪.fill(0.0)
	_血 = clampi(_血, 0, _上限)
	queue_redraw()


## 现在剩几颗。比上一次少的那几颗会闪白。
func 设血量(n: int) -> void:
	var 旧 := _血
	_血 = clampi(n, 0, _上限)
	if _血 < 旧:
		for i in range(_血, 旧):
			if i < _闪.size():
				_闪[i] = 闪时长
	queue_redraw()


func 取血量() -> int:
	return _血


func _draw() -> void:
	var 屏高 := size.y if size.y > 100.0 else 720.0
	var 心宽 := 列数 * 格
	var 心高 := 心图.size() * 格
	var y := 屏高 - 边距 - 心高
	for i in _上限:
		var x := 边距 + float(i) * (心宽 + 间距)
		var 闪 := float(_闪[i]) if i < _闪.size() else 0.0
		_画一颗(x, y, i < _血, 闪)


func _画一颗(x: float, y: float, 满: bool, 闪: float) -> void:
	var 白 := 闪 / 闪时长
	for r in 心图.size():
		for c in 列数:
			if 心图[r][c] == 0:
				continue
			var 边 := _是边缘(r, c)
			var 色: Color
			if 满:
				色 = 满暗 if 边 else 满色
				# 左上角几格当高光，才是「有心形立体感」而不是一块红
				if not 边 and r <= 1 and c <= 2:
					色 = 满亮
			else:
				色 = 空边 if 边 else 空色
			if 白 > 0.0:
				色 = 色.lerp(Color(1, 1, 1), 白 * 0.9)
			draw_rect(Rect2(x + float(c) * 格, y + float(r) * 格, 格, 格), 色)


## 这个点阵格是不是心形的外轮廓（上下左右有一个空）。
func _是边缘(r: int, c: int) -> bool:
	var 邻 := [[-1, 0], [1, 0], [0, -1], [0, 1]]
	for d in 邻:
		var rr: int = r + int(d[0])
		var cc: int = c + int(d[1])
		if rr < 0 or rr >= 心图.size() or cc < 0 or cc >= 列数:
			return true
		if 心图[rr][cc] == 0:
			return true
	return false
