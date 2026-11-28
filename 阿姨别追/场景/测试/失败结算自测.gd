extends Node
## 失败结算自测 —— 「学生被打瘫 → 楼里只剩他一个 → 判负 → 游戏结束 → Enter 重开」整条链的回归。
##
## 验收口径（主人 2026-11-15 拍板，当天又改了一次）：
## **瘫了不算输，只有「场上的学生只剩他一个人」才算**。主场景4 只摆了一个学生，
## 所以他被打空两格 ≡ 楼里只剩他一个 → 判负、结算盖上来宣布对局结束；
## 瘫着的不能再蹭爬、不能自救；Enter 重开、账本清空。
## 「有队友在楼里就不判负」那半边由 `阿姨打人自测` 与 `出口判赢自测` 守着。
##
## 【为什么实例化主场景4】结算界面跟地图走、只挂在这一张图上，这里照原样测；
## 没挂结算的图里打瘫人只记账不算终局——那半边由阿姨打人自测守着（自救必须还能用）。
##
## 【static 是干嘛的】Enter 会把本测试场景原样重载一遍：static 变量挂在脚本上、
## 不跟着场景重置，用它分清「第一轮」和「重载后的第二轮」，两轮结果攒在一起打印。
##
## 用法：Godot --headless --path . res://场景/测试/失败结算自测.tscn

const 关卡 := "res://场景/测试/主场景4.tscn"

static var r: Dictionary = {}
static var 通过数: int = 0
static var 失败数: int = 0
static var 第二轮: bool = false

var 图
var 生
var 结算


func _ready() -> void:
	if 第二轮:
		# ── Enter 重载后的半场：能站在这里就说明重开真的发生了 ──
		_记("⑤ 按 Enter 真的重载了场景（第二轮在跑）", true)
		_记("⑥ 重载后账本清空（没死人、没终局旗）",
			Match.died.is_empty() and not Match.对局结束)
		_收尾()
		return
	第二轮 = true

	图 = load(关卡).instantiate()
	add_child(图)
	await _等(60)
	# 剧情判定区留着会召唤阿姨出来搅局：本测只盯结算这一条，死亡直接调被打中来造
	var 判 = 图.get_node_or_null("判定区")
	if 判 != null:
		判.已触发 = true
	生 = 图.get_node("student")
	结算 = 图.get_node_or_null("结算")
	Director.set_control(生)

	_记("⓪ 结算节点挂在主场景4上", 结算 != null)
	_记("⓪ 场上只有他一个学生（所以瘫了就该判输）", Match.在场学生().size() == 1)
	if 结算 == null:
		_收尾()
		return

	# ── ① 挨一棍：只掉血，不判死、不结算 ──
	生.被打中(1.0)
	await _等(20)
	_记("① 挨一棍只掉血（账本没死人、没终局旗）",
		Match.died.is_empty() and not Match.对局结束)
	_记("① 结算还没盖上来", not 结算._遮罩.visible)

	# ── ② 第二棍打空：瘫即死，结算当场盖上来 ──
	生.被打中(1.0)
	await _等(20)
	_记("② 两格打空 → 账本记死", Match.is_dead(生))
	_记("② 终局旗立起来了", Match.对局结束)
	_记("② 结算盖上来（遮罩可见）", 结算._遮罩.visible)
	_记("② 标题写着死者的名字", 结算._标题.text == "%s 阵亡" % 生.name)

	# ── ③ 死了不许自救：按满自救读条也站不起来 ──
	Input.action_press("self_rescue")
	await _等(150)      # 自救读条 2.0 秒 = 120 帧，多等 30 帧富余
	Input.action_release("self_rescue")
	_记("③ 死了按 H 自救不了（还瘫着）", 生.瘫痪 and 生.血量 <= 0)

	# ── ④ 死了不许蹭爬：按住方向键不许挪 ──
	var 起x: float = 生.global_position.x
	Input.action_press("right")
	await _等(40)
	Input.action_release("right")
	_记("④ 死了按方向键蹭不动（位移 < 2px）",
		absf(生.global_position.x - 起x) < 2.0)

	# ── ⑤ Enter 重开：合成真键盘事件走完整输入链，结果由第二轮接着记 ──
	var 键 := InputEventKey.new()
	键.keycode = KEY_ENTER
	键.pressed = true
	Input.parse_input_event(键)
	await _等(30)
	# 走到这一步还没被重载带走，说明 Enter 没接上——记一笔失败，让人看得见
	_记("⑤ 按 Enter 触发重载（30 帧内没离开本场景）", false)
	_收尾()


func _记(项: String, 通过: bool) -> void:
	r[项] = "✅" if 通过 else "❌"
	if 通过:
		通过数 += 1
	else:
		失败数 += 1


func _收尾() -> void:
	print("=== 失败结算自测 ===")
	for key in r:
		print("  %s: %s" % [key, r[key]])
	print("=== 通过 %d 项 / 失败 %d 项 ===" % [通过数, 失败数])
	get_tree().quit(0)


func _等(帧: int) -> void:
	for i in 帧:
		await get_tree().physics_frame
