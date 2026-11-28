extends Area2D
## 场景切换 —— 走到这里就淡出，换到另一张主场景。
##
## 【为什么要有它】一张图塞下整栋楼，节点多、加载慢，镜头也容易穿帮。
## 现在按楼层/区域拆成 A/B/C 三张主场景，各自只装自己那一段，
## 走到楼梯口/门口就换图，设备只加载眼前这一张。
##
## 【它不负责什么】不存档、不记剧情、不搬钥匙。
## 剧情进度在 `Story`（autoload），门锁在 `Match`（autoload），
## 目标场景里的学生是重新生成的 —— 所以切换点只放在「一段戏的结尾」，
## 不放在需要把手里东西带过去的半路上。
##
## 要求键】非空时，`Story` 里没有这一笔就不切。防止玩家乱跑跳关。
## 发放键】非空时，真正切走的那一刻记一笔进度（小游戏通关就靠它开门）。
##         放在「切走前」记，而不是进图就记 —— 免得还没通关就把关跳了。
##
## 【2026-11-28 加：按 F 才进】小游戏入口不能再「碰到就传送」，
##   否则玩家沿主线往右走会被自动吸进与剧情无关的小游戏。
##   开关 `need_press` 默认 false —— 主线的出口、小游戏内部的接力一律保持原样，
##   只有明确打开它的入口（A2/A3/A4 的谜题入口）才改成「站在光圈里按 F」。
##   打开后还会在入口处生成立柱光标记：不按 F 也能看出这里是个可交互物，
##   键没拿到时按 F 会红闪一下并给出提示，而不是毫无反馈。

const 规则 := preload("res://数据/通用规则.gd")

## 目标主场景（.tscn 路径）。
@export_file("*.tscn") var target_scene: String = ""
## 非空时，必须先有这个剧情进度才允许切。
@export var required_key: String = ""
## 非空时，切走前记一笔这个进度。
@export var grant_key: String = ""
## 非空时，切走前把这一关记为通关（填关卡编号，如 "1-2"）。由 `Levels` 记解锁进度。
@export var complete_stage: String = ""
## 淡出用时（秒）。策划案 §2.2：通关淡出 0.6~0.8 秒。
@export var fade_time: float = 0.7
## 是否必须站在里面按 F 才进（小游戏入口用）。false = 旧的「碰到就切」。
@export var need_press: bool = false
## 是否在入口处生成立柱光标记，把「这里能进」画出来。
## 默认 false —— 校门、门厅这类本来就一眼能认的出口不需要光柱；
## 只有「玩家可能看不出能交互」的小游戏入口才显式打开。
@export var show_marker: bool = false

var _已切: bool = false
## 此刻站在判定区里的学生（按 F 时取最近的那个）
var _身在其中: Array = []
var _标记: Node2D = null


func _ready() -> void:
	collision_layer = 0
	collision_mask = 规则.场上有个人
	monitorable = false
	body_entered.connect(_有人进来)
	if need_press:
		body_exited.connect(_有人出去)
	if show_marker:
		_做标记()


func _有人进来(body: Node) -> void:
	if _已切:
		return
	if not body.is_in_group("student"):
		return
	if need_press:
		if not _身在其中.has(body):
			_身在其中.append(body)
		return          # 按 F 才进，见 _physics_process
	_尝试切(body)


func _有人出去(body: Node) -> void:
	_身在其中.erase(body)


func _physics_process(_delta: float) -> void:
	if not need_press or _已切 or _身在其中.is_empty():
		return
	if not Input.is_action_just_pressed("interaction"):
		return
	var 谁: Node = null
	var 最近 := INF
	for n in _身在其中:
		if n == null or not is_instance_valid(n):
			continue
		var d: float = global_position.distance_to((n as Node2D).global_position)
		if d < 最近:
			最近 = d
			谁 = n
	if 谁 != null:
		_尝试切(谁)


func _尝试切(body: Node) -> void:
	if _已切:
		return
	if not body.is_in_group("student"):
		return
	if required_key != "" and not Story.有进度(required_key):
		_锁住了()
		return
	_已切 = true
	if grant_key != "":
		Story.记进度(grant_key)
	if complete_stage != "":
		Levels.完成关卡(complete_stage)
	_切()


## 键没拿到：红闪一下 + 打印一行，让玩家知道「这里能进，但还差东西」。
func _锁住了() -> void:
	print("[场景切换] %s 还差钥匙（%s），先别进" % [name, required_key])
	if _标记 == null:
		return
	var tw := create_tween()
	tw.tween_property(_标记, "modulate", Color(1.6, 0.55, 0.55, 1), 0.12)
	tw.tween_property(_标记, "modulate", Color(1, 1, 1, 1), 0.28)


## 立柱光：一个宽一点的冷光柱 + 一根更亮的内芯，缓慢呼吸。
## 纯代码生成，不占美术资源，也不改场景文件。
func _做标记() -> void:
	var 根 := Node2D.new()
	根.name = "入口光柱"
	根.z_index = 5
	add_child(根)

	var 外 := Polygon2D.new()
	外.color = Color(0.45, 0.85, 1.0, 0.10)
	外.polygon = PackedVector2Array([
		Vector2(-15, 0), Vector2(15, 0), Vector2(10, -112), Vector2(-10, -112)])
	根.add_child(外)

	var 内 := Polygon2D.new()
	内.color = Color(0.72, 0.94, 1.0, 0.34)
	内.polygon = PackedVector2Array([
		Vector2(-5, 0), Vector2(5, 0), Vector2(3, -104), Vector2(-3, -104)])
	根.add_child(内)

	# 底座光池：让「脚踩进来」这件事在地面上先看出来
	var 池 := Polygon2D.new()
	池.color = Color(0.55, 0.88, 1.0, 0.30)
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 26.0, sin(a) * 7.0))
	池.polygon = pts
	根.add_child(池)

	var tw := create_tween().set_loops()
	tw.tween_property(根, "modulate:a", 0.55, 1.2).set_trans(Tween.TRANS_SINE)
	tw.tween_property(根, "modulate:a", 1.0, 1.2).set_trans(Tween.TRANS_SINE)
	_标记 = 根


## 真正换场交给「地图管理」—— 本组件只当场景里的一个薄壳：
## 判定（钥匙 / 记进度）留在这里，换场动作、黑幕、防半成品统一归 MapManager。
func _切() -> void:
	if target_scene == "":
		return
	MapManager.切到路径(target_scene, fade_time)


## 程序主动换场：选关页点格子、暂停菜单「重开本关 / 回关卡选择」、结局返回都走这里。
## 黑幕现在挂在「地图管理」身上，由它统一揭开 / 收掉，不会在 root 上留一层永久黑幕。
func 切到(路径: String, 淡出秒: float = 0.7) -> void:
	if _已切 or 路径 == "":
		return
	_已切 = true
	target_scene = 路径
	fade_time = 淡出秒
	_切()


## 无缝直切：两张图自己已经把画面接好（同样的背景、地砖、站位）时用这个 ——
## 不盖黑幕、不淡出，直接换场景。开始界面点「开始」现在直接走 MapManager.切到("第一关")；
## 这个方法留给以后别的「画面接得上」的两张图。
func 直切(路径: String) -> void:
	if _已切 or 路径 == "":
		return
	_已切 = true
	MapManager.切到路径(路径, 0.0)
