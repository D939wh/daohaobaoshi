extends Control
## 结局定格 —— 1-5 走进白光后的画面。停 2.5 秒，自动淡出回关卡选择页。
## 策划案 §五：一张定格画面即可，不做字幕长卷。

const 停留秒数 := 2.5


func _ready() -> void:
	await get_tree().create_timer(停留秒数).timeout
	Levels.回选关页()
