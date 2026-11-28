extends Node2D
## 黑液怪预览：常态 + 4 段拉伸攻击，各拍一张到 素材/特效/黑液怪/。
## 用 法：直接跑这个场景，完事自动退出；截图顺序见 _ready。

const 目录 := "res://素材/特效/黑液怪/"

var _皮: Node2D


func _ready() -> void:
	_皮 = $宿管/AnimatedSprite2D
	await _等(0.9)                       # 等涌起演完、红眼亮起
	await 拍("预览_常态")
	for n in 4:
		_皮.强制攻击 = n
		await _等(1.0)                   # 蓄力 0.35 + 出手保持，1.0 秒正好在伸得最远附近
		await 拍("预览_攻击%d" % n)
	_皮.强制攻击 = -1
	print("[预览] 5 张拍完，退出")
	get_tree().quit()


func 拍(名: String) -> void:
	await RenderingServer.frame_post_draw
	var 图 := get_viewport().get_texture().get_image()
	图.save_png(目录 + 名 + ".png")
	print("[预览] 已存 ", 名)


func _等(s: float) -> void:
	await get_tree().create_timer(s).timeout
