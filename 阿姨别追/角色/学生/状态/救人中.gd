extends "res://组件/状态机/状态.gd"
## 救人中 —— 站着按住 H 拉身边瘫倒的队友，需要按住 `拉起读条` 秒。
##
## `正常.gd` 先设好目标（`设拉人目标()`）再切到本状态；本状态不重复查找目标。
## 任何方式离开都会调用 `取消救人()`，保证读条被收起。

const 状态名 := preload("res://角色/学生/状态/状态名.gd")


func 进入(_上个: String = "") -> void:
	var h = host
	h.拉人开场()


func 每帧(delta: float) -> void:
	var h = host

	# 松手 → 这次作废，进度清零
	if not Input.is_action_pressed("self_rescue"):
		h.取消救人()
		机器().切(状态名.正常)
		return

	# 拉着拉着他没了 / 不瘫了 / 被扛走了 → 拉不下去
	var 目标 = h.拉人目标()
	if not is_instance_valid(目标) or not 目标.瘫痪 or 目标.被扛着:
		print("[学生] 救人中断：目标已经不在原地瘫着了")
		h.取消救人()
		机器().切(状态名.正常)
		return

	var 拉满: bool = h.拉人推进(delta)
	h.换色(Color(1.0, 1.0, 0.75))          # 淡黄 = 正在用力拉

	if 拉满:
		h.取消救人()                         # 先收自己的条，再让对方站起来
		目标.拉起()
		print("[学生] 拉起来了：%s" % 目标.name)
		机器().切(状态名.正常)
		return

	# 读条期间站着不动，但重力照常
	h.velocity.x = 0.0
	通用重力(h, delta)
	h.move_and_slide()


func 离开(_下个: String = "") -> void:
	# 无论怎么离开，都把这次救援收干净（进度归零、颜色还原、条收起）。
	# 已经收过再收一次是幂等的（取消救人 里全是置空操作），不用另外判。
	host.取消救人()
