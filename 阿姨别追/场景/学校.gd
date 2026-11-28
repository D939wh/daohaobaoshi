extends Node2D
## 学校（开场一屏）—— 固定镜头，玩家从校门口走进校园。
##
## 为什么不让学生自带相机：这张图是「一屏远景」，镜头要一直框住整座校门，
## 跟着人跑反而会把画框带出图外。学生的 Camera2D 在这里关掉，用固定机位。
##
## 校门本身是一个 `场景切换`（Area2D）：走进去就淡出，进过道。

@onready var _镜头: Camera2D = $镜头


func _ready() -> void:
	var 学生 := $student as Node2D
	var 镜头 := 学生.get_node_or_null("Camera2D") as Camera2D
	if 镜头 != null:
		镜头.enabled = false
	_镜头.make_current()
	_镜头.reset_smoothing()
