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

const 规则 := preload("res://数据/通用规则.gd")

## 目标主场景（.tscn 路径）。
@export_file("*.tscn") var target_scene: String = ""
## 非空时，必须先有这个剧情进度才允许切。
@export var required_key: String = ""
## 非空时，切走前记一笔这个进度。
@export var grant_key: String = ""
## 淡出用时（秒）。
@export var fade_time: float = 0.35

var _已切: bool = false


func _ready() -> void:
	collision_layer = 0
	collision_mask = 规则.场上有个人
	monitorable = false
	body_entered.connect(_有人进来)


func _有人进来(body: Node) -> void:
	if _已切:
		return
	if not body.is_in_group("student"):
		return
	if required_key != "" and not Story.有进度(required_key):
		return
	_已切 = true
	if grant_key != "":
		Story.记进度(grant_key)
	_切()


func _切() -> void:
	var 层 := CanvasLayer.new()
	层.layer = 100
	add_child(层)
	var 黑 := ColorRect.new()
	黑.color = Color(0, 0, 0, 0)
	黑.mouse_filter = Control.MOUSE_FILTER_IGNORE
	黑.position = Vector2.ZERO
	黑.size = get_viewport().get_visible_rect().size
	层.add_child(黑)
	var tw := create_tween()
	tw.tween_property(黑, "color", Color(0, 0, 0, 1), maxf(fade_time, 0.05))
	await tw.finished
	if target_scene != "":
		get_tree().change_scene_to_file(target_scene)
