extends "res://组件/状态机/状态.gd"
## 瘫痪 —— 两格血打空，趴在地上。不能跳、不能爬、不能交互，但能**蹭着慢慢挪**，
## 也能按住 H 自己爬起来。
##
## 【2026-11-11 主人定】瘫了不是钉死在地上：相当于背上压着一件**隐形 4 档搬运物** ——
## 速度、跳跃、攀爬的限制照 `数据/重量档位.gd` 的第 4 档执行（30% 速度、不能跳、不能爬）。
## 这里只用到「移速倍率」那一条，因为瘫着本来就没有跳和爬的代码 —— 想让爬得更快/更慢，
## 改档位表里 4 档的 `移速倍率`，别在这里另写一个数。
##
## `瘫痪` 由 `血量 <= 0` 派生，不单独存储。
## 被搬运走时本状态仍成立，放下后自动回到这里。

const 状态名 := preload("res://角色/学生/状态/状态名.gd")
## 重量档位表：「背上那个隐形重物」的唯一数据来源
const 重量档位 := preload("res://数据/重量档位.gd")
const 爬行档名 := "4"


func 每帧(delta: float) -> void:
	var h = host
	# 键盘归不归我（没被操控时不能因为别人按方向键就自己爬）
	var 受控: bool = h.受控()
	# 【2026-11-15 瘫即死】对局已结束（挂了结算的图里打空两格血）就彻底躺平：
	# 不吃方向键、不蹭爬、不自救——死了没有站起来的路。
	# 没挂结算的图里 `Match.对局结束` 永远是 false，这条不挡人，老自测照旧能爬能自救。
	if Match.对局结束:
		h.velocity.x = move_toward(h.velocity.x, 0.0, h.FRICTION * delta)
		通用重力(h, delta)
		h.move_and_slide()
		return

	# ── 爬行：4 档速度（隐形重物唯一露在外面的表现）───────
	var dir: float = Input.get_axis("left", "right") if 受控 else 0.0
	if dir != 0.0:
		var 目标速度: float = h.SPEED * float(重量档位.表[爬行档名]["移速倍率"])
		h.velocity.x = move_toward(h.velocity.x, dir * 目标速度, h.ACCEL * delta)
	else:
		h.velocity.x = move_toward(h.velocity.x, 0.0, h.FRICTION * delta)

	# 重力照常 —— 被放下 / 被搬到空中会自己落到地上
	通用重力(h, delta)

	# 只有当前被玩家操作时才响应 H 自救，避免一次按键让所有瘫痪角色同时起身。
	if 受控:
		_推进自救(h, delta)

	h.move_and_slide()


## 离开本状态时收尾：自救中途被扛走 / 被队友拉起，进度作废、头顶读条收起。
## 不清的话进度会留着半截 —— 下次瘫倒自救从中间续起，读条也残留在头顶。
## 自救成功自己爬起来的那条路不用管：走完时进度和读条已经自己清过了，这里再清一遍无副作用。
func 离开(_下个: String = "") -> void:
	host.清自救()


## 瘫痪时按住 H：自己爬起来。条走满 `自救读条` 秒站起，颜色由红变白。
func _推进自救(h, delta: float) -> void:
	if not Input.is_action_pressed("self_rescue"):
		h.清自救()
		if not h.被扛着:
			h.换色(h.瘫痪变色)
		return

	# 刚按下（进度还在 0）：开一根条。之后每帧只报进度，不重复开
	h.自救开场()

	var 比: float = h.自救推进(delta)
	h.换色(h.瘫痪变色.lerp(Color.WHITE, 比))

	if 比 >= 1.0:
		h.清自救()
		h.换色(Color.WHITE)
		h.拉起()                     # 血量补满 → 瘫痪 getter 自动变 false → 下一帧抢占切回正常
		print("[学生] 自救成功，自己爬起来了")
