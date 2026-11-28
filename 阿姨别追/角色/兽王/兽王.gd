extends Node2D
## 兽王（怪物三号）—— 一颗巨大的兽头，旁边跟着它巨大的爪子。
##
## 主人 2026-11-28 定：它由剧情用「召唤」生出来，**沿一条横线朝玩家冲**，
## 追 `追多久` 秒后淡出、直接消失。不是宿管那种会寻路、开门、搜索的 AI。
##
## 【为什么用 Node2D 而不是 CharacterBody2D】
##   它是一颗悬在半空的巨头，只需要「横向贴着玩家平移」；
##   这一段本来就排成一条长直线，不需要台阶 / 重力 / 推门。
##   所以不走 move_and_slide，也不吃重力，只改 position。
##
## 【和宿管共用什么】擦到玩家时调 `被打中(方向)` —— 和宿管的棍子同一个接口，
##   掉血 / 击退 / 瘫痪全由学生自己处理，这里不认识学生长什么样。

const 声音表 := preload("res://数据/声音表.gd")

## 冲起来的速度（像素/秒）。学生跑 200：比它快、但只快一点，
## 一路往右跑能进楼，站着不动就会被它慢慢压到脸上。
@export var 速度: float = 230.0
## 从出场到消失一共追多久（秒）。到点就淡出，不做无限追。
@export var 追多久: float = 8.0
## 到点后用多久淡出。
@export var 淡出时长: float = 0.7
## 擦到玩家是否直接判倒下（主人 2026-11-28 定：碰到就死）。
@export var 撞到就伤人: bool = true
## 头/爪横向离玩家多近算撞上（像素）。
@export var 撞击半径: float = 70.0
## 相对出生点再抬高多少（正数 = 往上）。默认 0，贴地横冲。
@export var 悬空高度: float = 0.0

## 头与爪相对身体原点的站位（朝右时，原点在脚下地面）。
## 底边贴地：0.10 × 1920 = 192 高的头，中心抬到 -96；爪子同理。
## 朝左时整体镜像。
const 头位 := Vector2(18.0, -96.0)
const 爪位 := Vector2(-95.0, -84.0)

var _目标: Node2D = null
var _已追: float = 0.0
var _淡出中: bool = false
var _失败中: bool = false
var _撞冷却: float = 0.0
var _吼计时: float = 0.0
var _方向: float = 1.0
## 第一帧才定位：`Summon` 是 add_child 之后才摆 world 坐标的，
## `_ready` 里读 global_position 会拿到 (0,0)，方向和站位都会错。
var _已定位: bool = false


func _physics_process(delta: float) -> void:
	if _淡出中 or _失败中:
		return
	if not _已定位:
		_定位()
		return

	_已追 += delta
	_撞冷却 = maxf(_撞冷却 - delta, 0.0)

	if _目标 != null and is_instance_valid(_目标):
		var dx := _目标.global_position.x - global_position.x
		_方向 = signf(dx)
		if _方向 == 0.0:
			_方向 = 1.0
		_面朝(_方向)
		# 只沿横线贴过去：y 保持出生那条线，这就是「长直线追逐」。
		global_position.x += _方向 * 速度 * delta

		# 擦到就判倒下（同一秒不重复结算；「碰到就死」走学生侧的 `被兽王撞`）
		var 横距 := absf(_目标.global_position.x - global_position.x)
		var 纵距 := absf(_目标.global_position.y - global_position.y)
		if 横距 <= 撞击半径 and 纵距 <= 140.0 and _撞冷却 <= 0.0:
			_撞冷却 = 1.0
			if 撞到就伤人 and _目标.has_method("被兽王撞"):
				_目标.被兽王撞(_方向)
				_失败回本关()

	# 低频脚步声：让画面外的大东西一直有动静
	_吼计时 -= delta
	if _吼计时 <= 0.0:
		_吼计时 = 0.8
		Events.发声(global_position, 声音表.档_很大, 声音表.来源_跑动)

	if _已追 >= 追多久:
		_开始淡出()


## 第一帧：真正摆好之后再认人和定方向。
## （`Summon` 要 add_child 之后才写 world 坐标，`_ready` 里读位置会拿到 0）
func _定位() -> void:
	_已定位 = true
	global_position.y -= 悬空高度
	_目标 = _找最近的玩家()
	if _目标 != null:
		_方向 = signf(_目标.global_position.x - global_position.x)
		if _方向 == 0.0:
			_方向 = 1.0
	_面朝(_方向)
	# 出场低吼：先声夺人
	Events.发声(global_position, 声音表.档_极大, 声音表.来源_跑动)
	print("[兽王] 出场：(%.0f, %.0f)｜追 %.1f 秒后消失" % [
		global_position.x, global_position.y, 追多久])


func _面朝(方向: float) -> void:
	var s := 1.0 if 方向 >= 0.0 else -1.0
	$头.flip_h = s < 0.0
	$爪.flip_h = s < 0.0
	$头.position = Vector2(头位.x * s, 头位.y)
	$爪.position = Vector2(爪位.x * s, 爪位.y)


func _找最近的玩家() -> Node2D:
	var 最近: Node2D = null
	var 最近距 := INF
	for n in get_tree().get_nodes_in_group("student"):
		if n is Node2D:
			var d := global_position.distance_to((n as Node2D).global_position)
			if d < 最近距:
				最近距 = d
				最近 = n
	return 最近


func _开始淡出() -> void:
	if _淡出中:
		return
	_淡出中 = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 淡出时长)
	tw.tween_callback(queue_free)
	print("[兽王] 追满 %.1f 秒，淡出消失" % 追多久)


## 撞到玩家：先让学生倒地，再淡出回到本关开头。
## 策划案 §2.4：1-1 的兽王碰到即倒下，回到本关开头，不退回上一关。
func _失败回本关() -> void:
	if _失败中:
		return
	_失败中 = true
	await get_tree().create_timer(0.9).timeout
	if is_instance_valid(self):
		Levels.重开本关()
