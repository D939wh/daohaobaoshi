extends "res://组件/状态机/状态.gd"
## 正常 —— 站着/走着/跳着，未被钉住、未瘫痪、未被搬运。
##
## 顺序：交互 → 跳跃手感 → 左右速度 → move_and_slide。
## 负重通过倍率参数生效，不额外拆状态。

const 状态名 := preload("res://角色/学生/状态/状态名.gd")


func 每帧(delta: float) -> void:
	var h = host

	# ── H：拉队友 ─────────────────────────────────────────
	# 站着按 H = 拉身边瘫倒的队友。自救由 瘫痪.gd 处理。
	# 蓄力中不接：正在掂量扔多远，不该被一按就拽走
	if not h.蓄力中() and Input.is_action_just_pressed("self_rescue"):
		var 目标 = h.贴身队友()
		if 目标 != null:
			h.设拉人目标(目标)
			机器().切(状态名.救人中)
			return
		print("[学生] 身边没有瘫倒的队友")

	# ── X：束缚（防身技能，2026-11-18 主人定）─────────────────
	# 蓄力中不接（同 H 的理由）：掂量扔多远的那几秒不该被别的动作搅局。
	# 瘫痪 / 旁观等状态不接这个键 —— 只有站着能按，跟 E / F 一个待遇。
	if not h.蓄力中() and Input.is_action_just_pressed("subdue_monster"):
		h.按X束缚()

	# ── E / F / Q / R / S ─────────────────────────────────
	_处理按键(h, delta)

	# ── 跳跃整套手感：顶点定格 / 快落 / 土狼宽限 / 跳跃记账 / 起跳 / 松手小跳 ──
	# 高度 h ∝ v²，要让高度减半，初速乘 √0.5（倍率表在角色身上）
	h.跳跃手感(delta, Input.is_action_just_pressed("jump"), Input.is_action_just_released("jump"))

	# ── 左右速度 ──────────────────────────────────────────
	var dir := Input.get_axis("left", "right")
	var sprint_held := Input.is_action_pressed("sprint")   # 按住 Shift = 慢走
	if dir != 0.0:
		var slow_ok: bool = sprint_held and h.is_on_floor() and h.可否慢走
		var target: float = (h.SLOW_SPEED if slow_ok else h.SPEED) * h.移速倍率
		var accel: float = h.SLOW_DECEL if slow_ok else h.ACCEL
		var same_dir := signf(h.velocity.x) == signf(dir)
		if not (not h.is_on_floor() and same_dir and absf(h.velocity.x) > target):
			h.velocity.x = move_toward(h.velocity.x, dir * target, accel * delta)
	else:
		h.velocity.x = move_toward(h.velocity.x, 0.0, h.FRICTION * delta)

	# ── 脚下出声：Shift 慢走 = 1 档，常走 / 跑 = 2 档 ──────
	# 认「真的在慢走」而不是「按着 Shift」：负重时禁慢走，
	# 那时按着 Shift 也是 2 档的动静 —— 别让玩家按住 Shift 就凭空变安静。
	var 慢走中: bool = sprint_held and h.is_on_floor() and h.可否慢走 and dir != 0.0
	h.走出动静(delta, 慢走中)

	h.move_and_slide()


## 按键分工：
##   E open_door    开门（手上占着时不开，得先按 F 放下）
##   F interaction  搬东西 / 搬人。手上有东西：按住蓄力、松手抛出（短按 = 原地放下）；
##                  空手：依次试箱子·道具 → 扛队友
##   Q use_item     使用道具
##   R insert_key   把手上的东西插进锁口
##   S down         从脚下可穿过的地板落下
##   X subdue_monster 束缚：把够得着的追捕者定住 2 秒（防身技能，2026-11-18 加）
func _处理按键(h, delta: float) -> void:
	# 扛着的箱子 / 队友跟着人走（箱子按档位挂胸前或脚边，队友拖在脚边）
	h.同步搬运跟随()

	# 蓄力中：只认「松开 F」和左右方向，其他键一律不接 ——
	# 半路去开门 / 用道具会把「扔多远」这件事搅乱，也会让头顶的力条突然消失
	if h.蓄力中():
		h.推进蓄力(delta)
		if Input.is_action_just_released("interaction"):
			h.松开交互()
		return

	# E：开门。独立一个键，门口堆着箱子也不会被 F 抢走
	if Input.is_action_just_pressed("open_door"):
		h.开门()

	# F：搬箱子 / 搬人。手上有东西先蓄力，否则按优先级挑一件
	if Input.is_action_just_pressed("interaction"):
		h.交互键()

	if Input.is_action_just_pressed("use_item") and h.有道具():
		h.用道具()

	if Input.is_action_just_pressed("insert_key"):
		h.插钥匙()

	# S 键：摘掉「可以穿过的地板」层，由 student.gd 的 _推进下穿 挂回。
	if Input.is_action_just_pressed("down") and h.is_on_floor():
		h.开始下穿()


## 切走（瘫了 / 被扛 / 被切控制权）时蓄力作废：
## 东西还留在手上，头顶那根力条必须收掉，否则会一直挂在身上。
func 离开(_下个: String = "") -> void:
	host.取消蓄力()
