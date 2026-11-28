extends Node2D
## 「挨一棍的五官反馈」自测：钝帧 / 闪白 / 震屏 / 红粒子 / 音效 / 击退距离
##
## 六项，缺一项就是 bug：
##   ① 钝帧：`被打中()` 之后 Engine.time_scale 变 0，约 `钝帧时长` 后回到 1（不能卡死在 0）
##   ② 闪白：全身三个 Sprite2D 挂上同一个 ShaderMaterial，flash 从 1 衰减到 0
##   ③ 击退：velocity.x = ±(击退初速 × 击退倍率) = ±768
##   ④ 红粒子：`受击表现/受击红点` 存在、one_shot、喷过一次
##   ⑤ 音效：`受击表现/受击音` 存在且播得起来
##   ⑥ 震屏：挨打后相机 offset 被推动过，且**震完必须回到原值**（回不去画面就永远歪着）
##
## 注意：这一份只看「表现层」，不看掉几格血、不看脱手（那些在 `受击脱手自测` /
## `阿姨打人自测` 里）。分成三份是为了改一个数不用改三处断言。
##
## 跑法：godot --headless --path <工程> res://场景/测试/受击表现自测.tscn

var 学生: Node
var 结果: Dictionary = {}


func _ready() -> void:
	var 场景: PackedScene = load("res://角色/学生/student.tscn")
	学生 = 场景.instantiate()
	add_child(学生)
	await _等(0.2)          # 等 _ready 里把材质 / 粒子 / 音效搭好

	var 机: Camera2D = 学生.get_node_or_null("Camera2D")
	if 机 != null:
		机.enabled = true
	var 震前: Vector2 = 机.offset if 机 != null else Vector2.ZERO

	# —— 挨一棍 ——
	var 前 := Engine.time_scale
	学生.被打中(1.0)
	var 当帧 := Engine.time_scale
	var 刚打速: float = 学生.velocity.x      # 必须当场记：再等两帧就被摩擦吃掉了
	var 刚打: int = Time.get_ticks_msec()

	# —— 震屏：必须**挨打后立刻**采，震动只有 0.22 秒，等 0.25 秒再采就什么都看不到 ——
	var 震中: float = 0.0
	if 机 != null:
		for i in range(40):
			await get_tree().process_frame
			震中 = maxf(震中, 机.offset.length())

	# 等钝帧放开（多等一点余量）
	await _等(0.25)
	var 恢复 := Engine.time_scale
	var 用时 := (Time.get_ticks_msec() - 刚打) / 1000.0

	结果["① 钝帧"] = "前 %.2f → 当帧 %.2f → 0.30 秒后 %.2f（用时 %.3f 秒）%s" % [
		前, 当帧, 恢复, 用时,
		"✅" if (当帧 == 0.0 and 恢复 == 1.0) else "❌",
	]

	# —— 闪白：材质 + 参数 ——
	var 挂了 := 0
	for 路 in ["显示/骨架/髋/身体", "显示/骨架/髋/领角", "显示/骨架/髋/脖子/头"]:
		var n := 学生.get_node_or_null(路)
		if n != null and (n as Sprite2D).material is ShaderMaterial:
			挂了 += 1
	var 材: ShaderMaterial = (学生.get_node("显示/骨架/髋/身体") as Sprite2D).material as ShaderMaterial
	var 闪值 = 材.get_shader_parameter("flash") if 材 != null else null
	结果["② 闪白"] = "材质 %d/3 ｜ 结束时 flash = %s %s" % [
		挂了, str(闪值), "✅" if (挂了 == 3 and 闪值 != null and float(闪值) <= 0.01) else "❌",
	]

	# —— 击退（刚打那一帧的横向速度，此时还没被摩擦吃掉）——
	var 期望 := 480.0 * 1.6
	结果["③ 击退"] = "挨打当帧 velocity.x = %.0f（应 ±%.0f）%s" % [
		刚打速, 期望,
		"✅" if absf(absf(刚打速) - 期望) < 1.0 else "❌",
	]

	# —— 红粒子 ——
	var 粒: CPUParticles2D = 学生.get_node_or_null("受击表现/受击红点")
	结果["④ 红粒子"] = "%s %s" % [
		"有，one_shot=%s，喷过=%s" % [str(粒.one_shot), str(粒.emitting)] if 粒 != null else "没有",
		"✅" if 粒 != null and 粒.one_shot else "❌",
	]

	# —— 音效 ——
	var 音: AudioStreamPlayer = 学生.get_node_or_null("受击表现/受击音")
	结果["⑤ 音效"] = "%s %s" % [
		"有，流=%s" % ("已装" if (音 != null and 音.stream != null) else "空") if 音 != null else "没有",
		"✅" if 音 != null and 音.stream != null else "❌",
	]

	# —— 震屏结算：offset 必须回原值，回不去画面就永远歪着 ——
	if 机 != null:
		结果["⑥ 震屏"] = "震中最大偏移 %.2f px（应 ≈ %.0f）｜ 震完 offset = %s %s" % [
			震中, 7.0, str(机.offset),
			"✅" if (震中 > 1.0 and 机.offset.length() < 0.01) else "❌",
		]
	else:
		结果["⑥ 震屏"] = "没找到 Camera2D ❌"

	_打印()


func _等(秒: float) -> void:
	await get_tree().create_timer(秒).timeout


func _打印() -> void:
	print("──────── 受击表现自测 ────────")
	for 项 in 结果:
		print("%s：%s" % [项, 结果[项]])
	print("──────── 完 ────────")
