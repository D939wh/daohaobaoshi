extends CanvasLayer
## 暂停菜单 —— Esc 开关，打开时把整局冻住。策划案 §按键表：`暂停 | Esc | 暂停与设置`。
## 现在只放一件：垂直同步。以后要加设置项，往面板里塞，不用动这里的开关逻辑。
##
## 【为什么 process_mode = ALWAYS】本节点必须能在「已经被暂停」的时候还收到 Esc，
## 否则一旦 pause 就再也按不回来。同理根 Control 要 STOP 挡鼠标，免得点到下面还在跑的东西。

@onready var _根: Control = $根
@onready var _垂直同步: Button = $根/面板/垂直同步

var _同步开: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_根.visible = false
	get_tree().paused = false
	# 以当前真实状态为准（项目设置或上次运行留下的），不要瞎猜
	_同步开 = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	_刷按钮()
	_垂直同步.pressed.connect(_切垂直同步)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_开关()
		get_viewport().set_input_as_handled()


## Esc：开 → 停游戏；关 → 继续
func _开关() -> void:
	_根.visible = not _根.visible
	get_tree().paused = _根.visible
	if _根.visible:
		_垂直同步.grab_focus()   # 打开就聚焦，键盘也能操作（Enter / 空格切换）


func _切垂直同步() -> void:
	_同步开 = not _同步开
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if _同步开 else DisplayServer.VSYNC_DISABLED)
	_刷按钮()


func _刷按钮() -> void:
	_垂直同步.text = "垂直同步：%s" % ("开" if _同步开 else "关")
