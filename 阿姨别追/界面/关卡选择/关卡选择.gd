extends Control
## 关卡选择页 —— 游戏启动页。五格按顺序解锁：已通关亮起、可玩常亮、未解锁灰显。
## 这里只负责显示与点击，解锁进度全在 `Levels`（autoload）。

const 已通关色 := Color(0.95, 0.78, 0.47, 1.0)
const 已通关悬停色 := Color(1.0, 0.9, 0.62, 1.0)
const 可玩色 := Color(0.94, 0.93, 0.89, 1.0)

@onready var _格子: Array[Button] = [$格1, $格2, $格3, $格4, $格5]


func _ready() -> void:
	for i in _格子.size():
		var 条: Dictionary = Levels.关卡表[i]
		var 号 := str(条["编号"])
		var 钮 := _格子[i]
		钮.text = "%s    %s" % [号, 条["名称"]]
		钮.pressed.connect(_进关.bind(号))
		if Levels.已通关(号):
			钮.disabled = false
			钮.add_theme_color_override("font_color", 已通关色)
			钮.add_theme_color_override("font_hover_color", 已通关悬停色)
		elif Levels.可进入(号):
			钮.disabled = false
			钮.add_theme_color_override("font_color", 可玩色)
		else:
			钮.disabled = true
			钮.modulate = Color(1, 1, 1, 0.5)


func _进关(号: String) -> void:
	Levels.进入关卡(号)
