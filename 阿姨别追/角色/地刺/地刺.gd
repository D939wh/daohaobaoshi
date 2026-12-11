extends Node2D
## 地刺 —— 跑道上的障碍物：**踩上去会扎**（扣血还没接）。
##
## 【它是什么】谱面上「空白」的地方随机冒出来的铁刺，不是怪、也打不掉。
## 玩家只能按 K 换到空中排越过去 —— 和喵斯里「地面齿轮要跳过去」是同一个位置。
##
## 【站哪】原点在**底部中心**，摆在 `地面y`（580）那条线上，和学生的脚、怪的脚同一套口径。
##
## 【谁判踩中】不在这里判。关卡拿 `半宽像素()` 和学生的 x 比距离自己判，
## 判到了就调 `扎中()`。本脚本不认识血条、不认识关卡、也不认识玩家。
##
## 一根刺只扎一次（`已扎`）：扎完再踩上来不再重复算，避免站在刺上被连扣。

## 判定半宽（世界像素）：|学生x − 刺x| 小于它就算踩上。
const 半宽 := 30.0
## 刺有多高（画出来的），只影响观感。
const 高 := 46.0

## 已经扎过一次了。
var 已扎 := false

## 被扎后的红闪还剩多久。
var _闪 := 0.0

## 底座色 / 尖刺亮面 / 尖刺暗面 / 描边
const 底 := Color(0.10, 0.11, 0.14)
const 亮 := Color(0.80, 0.84, 0.91)
const 暗 := Color(0.52, 0.57, 0.66)
const 边 := Color(0.04, 0.05, 0.07)
const 红 := Color(1.0, 0.30, 0.26)


func _process(delta: float) -> void:
	if _闪 > 0.0:
		_闪 = maxf(_闪 - delta, 0.0)
		queue_redraw()


## 关卡判到踩中时调它：闪一下红。一根刺只算一次。
func 扎中() -> void:
	if 已扎:
		return
	已扎 = true
	_闪 = 0.20
	queue_redraw()


## 判定半宽（给关卡读）。
func 半宽像素() -> float:
	return 半宽


func _draw() -> void:
	var 闪 := _闪 / 0.20
	var 尖亮 := 亮.lerp(红, 闪)
	var 尖暗 := 暗.lerp(红, 闪)
	var 座 := 底.lerp(红, 闪 * 0.5)

	# 底座：一条厚板，顶沿亮一线
	draw_rect(Rect2(-34.0, -10.0, 68.0, 10.0), 边)
	draw_rect(Rect2(-32.0, -9.0, 64.0, 7.0), 座)
	draw_rect(Rect2(-32.0, -9.0, 64.0, 2.0), 座.lerp(Color(0.35, 0.38, 0.45), 0.8))

	# 三根尖刺：中间最高，两侧矮一截
	_一根刺(-20.0, 38.0, 尖亮, 尖暗)
	_一根刺(20.0, 38.0, 尖亮, 尖暗)
	_一根刺(0.0, 48.0, 尖亮, 尖暗)


## 一根三角刺：左半亮、右半暗，边描一圈深色，尖端点一点高光。
func _一根刺(cx: float, 刺高: float, 亮色: Color, 暗色: Color) -> void:
	var 底y := -9.0
	var 左 := Vector2(cx - 9.0, 底y)
	var 右 := Vector2(cx + 9.0, 底y)
	var 顶 := Vector2(cx, 底y - 刺高)

	# 左半（亮面）
	draw_colored_polygon(PackedVector2Array([左, 顶, Vector2(cx, 底y)]), 亮色)
	# 右半（暗面）
	draw_colored_polygon(PackedVector2Array([Vector2(cx, 底y), 顶, 右]), 暗色)
	# 描边
	draw_polyline(PackedVector2Array([左, 顶, 右]), 边, 1.6, true)
	# 尖端高光
	draw_rect(Rect2(cx - 1.5, 底y - 刺高 + 2.0, 3.0, 4.0), 亮色.lerp(Color.WHITE, 0.55))
