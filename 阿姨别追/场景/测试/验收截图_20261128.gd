extends Node2D
## 临时验收截图：把完整关卡_瓦片整张图按区拍下来（含昼夜 / 怪物）。
## 用完即删，不属于游戏内容。

const OUT_DIR := "D:/Git/调试工具/关卡重建-20261128/验收/"
const MAP_PATH := "res://场景/测试/完整关卡_瓦片.tscn"

var cam: Camera2D
var map: Node2D
var student: Node2D


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	map = load(MAP_PATH).instantiate()
	add_child(map)
	student = map.get_node("student")
	var sc := student.get_node_or_null("Camera2D")
	if sc != null:
		sc.enabled = false
		sc.queue_free()          # 学生的相机带平滑，留着会抢当前相机、截图会滞后
	await get_tree().process_frame

	cam = Camera2D.new()
	cam.zoom = Vector2(3, 3)
	cam.position_smoothing_enabled = false
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.enabled = true
	cam.make_current()
	await _frames(6)
	print("当前相机 = ", get_viewport().get_camera_2d())
	print("学生位置 = ", student.global_position)

	var 白天 := [
		{"n": "00_出生点", "x": -730, "y": 288, "z": 3.0},
		{"n": "01_书房", "x": -600, "y": 288, "z": 3.0},
		{"n": "02_校门", "x": 300, "y": 288, "z": 3.0},
		{"n": "03_过道", "x": 770, "y": 288, "z": 3.0},
		{"n": "04_前庭西", "x": 1120, "y": 288, "z": 3.0},
		{"n": "05_前庭东", "x": 1450, "y": 288, "z": 3.0},
		{"n": "06_走廊西", "x": 1900, "y": 288, "z": 3.0},
		{"n": "07_广播室", "x": 2450, "y": 288, "z": 3.0},
		{"n": "08_走廊东", "x": 2950, "y": 288, "z": 3.0},
		{"n": "09_教室西", "x": 3450, "y": 288, "z": 3.0},
		{"n": "10_教室东", "x": 4050, "y": 288, "z": 3.0},
		{"n": "11_楼梯间", "x": 4620, "y": 320, "z": 3.0},
		{"n": "12_地下西", "x": 5150, "y": 528, "z": 3.0},
		{"n": "13_地下中", "x": 5650, "y": 528, "z": 3.0},
		{"n": "14_梯子", "x": 6000, "y": 528, "z": 3.0},
		{"n": "15_连廊西", "x": 6300, "y": 128, "z": 3.0},
		{"n": "16_断口", "x": 6660, "y": 128, "z": 3.0},
		{"n": "17_连廊东", "x": 7050, "y": 128, "z": 3.0},
		{"n": "18_音乐教室", "x": 7750, "y": 128, "z": 3.0},
		{"n": "19_总控", "x": 8600, "y": 128, "z": 3.0},
		{"n": "20_门厅西", "x": 9100, "y": 288, "z": 3.0},
		{"n": "21_门厅东", "x": 9350, "y": 288, "z": 3.0},
		{"n": "22_大门", "x": 9600, "y": 288, "z": 3.0},
		{"n": "23_白光", "x": 9760, "y": 288, "z": 3.0},
	]
	for s in 白天:
		await _shot(s)

	# 全图览：缩小看一遍整张地图的接缝
	for s in [
		{"n": "50_全图_书房校外", "x": 0, "y": 288, "z": 1.5},
		{"n": "51_全图_走廊教室", "x": 2400, "y": 288, "z": 1.5},
		{"n": "52_全图_地下", "x": 5550, "y": 528, "z": 1.5},
		{"n": "53_全图_二层", "x": 7500, "y": 128, "z": 1.5},
		{"n": "54_全图_门厅", "x": 9300, "y": 308, "z": 1.5},
	]:
		await _shot(s)

	# 怪物实拍
	await _monster_shot("res://角色/兽王/兽王.tscn", "30_兽王", 2700, 2920, 2800, 288)
	await _monster_shot("res://角色/宿管/宿管.tscn", "31_宿管", 4560, 4750, 4660, 288)

	# 夜晚 / 战争
	student.global_position = Vector2(-730, 320)
	map.切换("黑夜", "和平", 0.0)
	await _frames(40)
	await _shot({"n": "40_教室_黑夜和平", "x": 3450, "y": 288, "z": 3.0})
	await _shot({"n": "41_走廊_黑夜和平", "x": 2400, "y": 288, "z": 3.0})

	map.切换("黑夜", "战争", 0.0)
	map.get_node("灯组").灭()
	await _frames(50)
	await _shot({"n": "42_走廊_黑夜战争", "x": 2400, "y": 288, "z": 3.0})
	await _shot({"n": "43_楼梯_黑夜战争", "x": 4600, "y": 320, "z": 3.0})
	await _shot({"n": "44_门厅_黑夜战争", "x": 9300, "y": 288, "z": 3.0})
	await _shot({"n": "45_教室_黑夜战争", "x": 3450, "y": 288, "z": 3.0})

	print("验收截图完成：", OUT_DIR)
	get_tree().quit()


func _monster_shot(path: String, 名: String, 怪x: float, 人x: float, 镜x: float, 镜y: float) -> void:
	student.global_position = Vector2(人x, 320)
	student.velocity = Vector2.ZERO
	var m: Node2D = load(path).instantiate() as Node2D
	map.add_child(m)
	m.global_position = Vector2(怪x, 320)
	# 宿管自带相机，拍图时会抢镜头；先关掉
	for c in m.find_children("*", "Camera2D"):
		c.enabled = false
		c.queue_free()
	cam.make_current()
	await get_tree().physics_frame
	await get_tree().physics_frame
	if m.has_method("set_physics_process"):
		m.set_physics_process(false)
	cam.global_position = Vector2(镜x, 镜y)
	cam.zoom = Vector2(3, 3)
	cam.reset_smoothing()
	await _frames(20)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + 名 + ".png")
	print("截图 ", 名)
	m.queue_free()
	await _frames(2)


func _shot(s: Dictionary) -> void:
	cam.global_position = Vector2(float(s["x"]), float(s["y"]))
	cam.zoom = Vector2(float(s["z"]), float(s["z"]))
	cam.reset_smoothing()
	await _frames(20)
	var vc := get_viewport().get_camera_2d()
	print("SHOT ", s["n"], " 目标=", cam.global_position, " 实际=", vc.global_position if vc != null else "无")
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_DIR + str(s["n"]) + ".png")
	print("截图 ", s["n"])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
