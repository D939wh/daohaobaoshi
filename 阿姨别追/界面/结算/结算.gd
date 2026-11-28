extends CanvasLayer
## 失败结算 —— 学生被打躺、且**楼里只剩他一个人**的那一刻，盖上来宣布「这一局输了」。
##
## 【判负口径记在哪】判定在 `student.gd` 的 `_检查判负()`：瘫了不算输，
## 只有「在场的学生只剩他一个」才算，那时往对局账本 `Match.register_death()` 记一笔并广播。
## 本文件只听广播，不认识学生、不认识宿管 —— 和出口判赢是同一套骨架（账本记账、界面收口）。
##
## 【为什么是地图上的节点、不进 Match】账本只记账不做界面；结算挂进哪张地图由地图自己决定。
## 现在只挂 `主场景4`（F5 主图）——没挂它的取证 / 自测场景里，打瘫人只记一笔账、
## 全场照跑，瘫着自救、扔瘫子进门口那些老断言一个都不受影响。
##
## 【「结束」的口径】宣布对局结束由本文件调 `Match.结束对局()`：瘫着的还能不能
## 蹭爬 / 自救看账本那面旗（见 `瘫痪.gd`），不看「死没死」——同一个死学生在
## 没挂结算的场景里还能按老规矩爬起来（阿姨打人自测在验这条）。
##
## 【重开】按 Enter：清账本 + 重载当前场景。特意不用 R——R 绑着「插钥匙」，
## 多人图里活着的队友还得插钥匙，结算不能把人家的键吃掉。

@onready var _遮罩: Control = $遮罩
@onready var _标题: Label = $遮罩/标题


func _ready() -> void:
	_遮罩.visible = false
	Match.student_died.connect(_on_student_died)


## 有学生死了：第一个死的盖上来宣布终局，后面再倒下不改口、不重播
func _on_student_died(谁: Node) -> void:
	if Match.对局结束:
		return
	Match.结束对局()
	_标题.text = "%s 阵亡" % 谁.name
	_遮罩.visible = true
	print("[结算] %s 阵亡，游戏结束（按 Enter 重开）" % 谁.name)


func _unhandled_input(event: InputEvent) -> void:
	if not Match.对局结束:
		return
	var 键 := event as InputEventKey
	if 键 == null or not 键.pressed or 键.echo:
		return
	if 键.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		重开()


## 重开一局：账本清空 → 当前场景重载。
## autoload 不跟着场景重载，必须先清账，不然新的一局背着上一局的死人和终局旗。
func 重开() -> void:
	Match.reset_match()
	# 换场统一走「地图管理」；拿不到场景路径时退回引擎自带的重载。
	var 场景 := get_tree().current_scene
	if 场景 != null and 场景.scene_file_path != "":
		MapManager.切到路径(场景.scene_file_path, 0.0)
	else:
		get_tree().reload_current_scene()
