extends Node2D
## 场景状态 —— 一张图自己的「时空档位」。只记自己的，只广播，不挨个命令节点。
##
## 【归属】状态是**这张图私有的账**（技术框架 §4.6）：
##   · 不进 autoload —— 它不该跨场景活着；
##   · 不跨场景传播 —— A 图切黑夜，B 图不受影响；
##   · 谁想知道「现在是白天吗」，问这张图（调 `是()`），别另存一份真相。
##
## 【它只干三件事】
##   ① 记住 时间（白天 / 黑夜）+ 记忆（和平 / 战争）两个枚举；
##   ② 自己换光照（CanvasModulate，唯一的「表现」由它亲自做）；
##   ③ 广播 `状态已切换` —— 场景内各层（贴图 / 灯 / 物件 / 字幕）自己听、自己变。
##
## 【两条铁规矩】（技术框架 §4.6，违反就返工）
##   1. 它**不挨个命令节点**。发一句「我变成 X 了」，谁想变谁自己听。
##   2. 切换**只换外观，地形碰撞一个字不动** —— 首版两状态共用同一套碰撞，
##      否则玩家会在切换瞬间掉下去 / 被卡在墙里。
##
## 【谁调它】只有 `Story` 的「切状态」动作（剧情表里一条戏），玩家不能任意按键切。

## 状态变了。场景内每一层自己接：换贴图、开关灯、显隐物件。
signal 状态已切换(时间: String, 记忆: String)

const 白天 := "白天"
const 黑夜 := "黑夜"
const 和平 := "和平"
const 战争 := "战争"

## 四种组合的光照色（乘在全场景上）。不是最终调色板，是灰盒阶段的「一眼能分辨」。
const 光色 := {
	"白天和平": Color(1.00, 0.99, 0.95),
	"黑夜和平": Color(0.58, 0.64, 0.78),
	"白天战争": Color(0.80, 0.72, 0.62),
	"黑夜战争": Color(0.44, 0.42, 0.50),
}

var 时间: String = 白天
var 记忆: String = 和平

## 每张主场景自己的开场状态。拆成多张图以后，B/C 图从上一段戏接着走，
## 不写这两个值就会在换图瞬间跳回白天·和平，穿帮得很明显。
@export_enum("白天", "黑夜") var start_time: String = "白天"
@export_enum("和平", "战争") var start_memory: String = "和平"

## 这张图的镜头活动范围（世界像素，x/y/宽/高）。空着 = 不限制。
## 拆图以后每张图都不大，必须卡住镜头，否则走到边上会看见图外的空白。
@export var camera_bounds: Rect2 = Rect2()

@onready var 光照: CanvasModulate = get_node_or_null("光照")


func _ready() -> void:
	时间 = start_time if start_time == 黑夜 else 白天
	记忆 = start_memory if start_memory == 战争 else 和平
	if 光照 == null:
		push_error("[场景状态] 场景根下面没有名为「光照」的 CanvasModulate —— 切状态不会有任何画面变化")
	else:
		光照.color = 光色[时间 + 记忆]
	_套镜头边界()


## 把学生自带 Camera2D 的活动范围卡在这张图里。
## 学生是场景里的实例，镜头跟着她走；图外的空白不能让它露出来。
func _套镜头边界() -> void:
	if camera_bounds.size == Vector2.ZERO:
		return
	var 学生 := get_node_or_null("student")
	if 学生 == null:
		return
	var 镜头 := 学生.get_node_or_null("Camera2D") as Camera2D
	if 镜头 == null:
		return
	镜头.limit_left = int(camera_bounds.position.x)
	镜头.limit_top = int(camera_bounds.position.y)
	镜头.limit_right = int(camera_bounds.position.x + camera_bounds.size.x)
	镜头.limit_bottom = int(camera_bounds.position.y + camera_bounds.size.y)
	镜头.limit_smoothed = true
	# 刚进图这一刻镜头还在上一张图的旧位置；平滑会把它从图外慢慢滑进来（开头镜头是歪的）。
	# 边界设好后立刻归位到「应该待的地方」，第一帧就是构图好的位置。
	镜头.reset_smoothing()


## 换档。由 `Story` 的「切状态」动作调用；参数是中文枚举字符串（"白天"/"黑夜"、"和平"/"战争"）。
## 已经是这个组合就什么都不做（同一块判定区来回踩不会反复闪）。
func 切换(新时间: String, 新记忆: String, 过渡: float = 0.8) -> void:
	var t := 白天 if 新时间 == 白天 else 黑夜
	var m := 和平 if 新记忆 == 和平 else 战争
	if t == 时间 and m == 记忆:
		return
	时间 = t
	记忆 = m
	print("[场景状态] 切到 %s·%s（过渡 %.1f 秒）" % [时间, 记忆, 过渡])
	if 光照 != null:
		var tw := create_tween()
		tw.tween_property(光照, "color", 光色[时间 + 记忆], maxf(过渡, 0.05))
	# 广播放在换光的**同一刻**：各层自己决定要不要渐变，不要等光照走完。
	状态已切换.emit(时间, 记忆)


## 「现在是白天·和平吗」—— 别处想判断状态就调这个，别自己去读别人的变量。
func 是(问时间: String = "", 问记忆: String = "") -> bool:
	if 问时间 != "" and 问时间 != 时间:
		return false
	if 问记忆 != "" and 问记忆 != 记忆:
		return false
	return true
