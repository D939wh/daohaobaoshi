extends CanvasLayer
## 暂停菜单 —— Esc 开关，打开时把整局冻住。
## 策划案 §五：继续 / 重开本关 / 回关卡选择；垂直同步设置继续留在这里。
##
## 【为什么 process_mode = ALWAYS】本节点必须能在「已经被暂停」的时候还收到 Esc，
## 否则一旦 pause 就再也按不回来。同理根 Control 要 STOP 挡鼠标，免得点到下面还在跑的东西。

@onready var _根: Control = $根
@onready var _继续: Button = $根/面板/继续
@onready var _重开本关: Button = $根/面板/重开本关
@onready var _回关卡选择: Button = $根/面板/回关卡选择
@onready var _垂直同步: Button = $根/面板/垂直同步

var _同步开: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_根.visible = false
	get_tree().paused = false
	# 以当前真实状态为准（项目设置或上次运行留下的），不要瞎猜
	_同步开 = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	_刷按钮()
	_继续.pressed.connect(_继续游戏)
	_重开本关.pressed.connect(_重开)
	_回关卡选择.pressed.connect(_回选关)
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
		_继续.grab_focus()   # 打开就聚焦，键盘也能操作


func _继续游戏() -> void:
	_根.visible = false
	get_tree().paused = false


## 重开本关：淡出后回到这一关的第一张图（关卡编号由 `Levels` 按当前场景反查）。
func _重开() -> void:
	Levels.重开本关()


func _回选关() -> void:
	Levels.回选关页()


func _切垂直同步() -> void:
	_同步开 = not _同步开
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if _同步开 else DisplayServer.VSYNC_DISABLED)
	_刷按钮()


func _刷按钮() -> void:
	_垂直同步.text = "垂直同步：%s" % ("开" if _同步开 else "关")
