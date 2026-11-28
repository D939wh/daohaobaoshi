extends Node
## 束缚技能自测（2026-11-18 加，防身技能的第一个自测）
## 跑法：Godot --headless 场景/测试/束缚自测.tscn
## 验六件事：
##   ① 按 X 落空（太远）→ 不进僵直
##   ② 贴身按 X → 进「僵直」、刹车、收招、变色
##   ③ 僵直中 AI 全停：僵直没结束，状态被钉死在「僵直」（2 秒窗口成立的核心）
##   ④ 僵直中手控也抢不走（切到她按方向键，位移应为 0）
##   ⑤ 挥击被打断：抬手到一半按 X，棍子收回、不掉血
##   ⑥ 2 秒后自动恢复 + 冷却期内（8 秒）再按无效
##
## 【布景为什么这么搭】前两轮挂在「AI 追击把站位搅乱」：她看见学生就冲过来挥棍，
## 0.3 秒的等待窗里学生已经被扫飞 70px、距离全错。本轮起宿管全程**手控**
## （`Director.set_control(k)`：AI 不追人、站位我们自己钉），只有 ⑤ 要她起手，
## 直接调 `_挥击()`，不赌「她什么时候看见」。
## 学生站走廊中段 y=352（走位自测同款地平线），离门和判定区都远。

const 规则 := preload("res://数据/通用规则.gd")
const 宿管场景 := preload("res://角色/宿管/宿管.tscn")

var r := {}
var s: CharacterBody2D     # 学生
var k: CharacterBody2D     # 宿管（测试生成）
var scene: Node


func _ready() -> void:
	# 主场景4 整个实例化进来：autoload（Director / Match / Events）照常跑
	var packed: PackedScene = load("res://场景/测试/主场景4.tscn")
	scene = packed.instantiate()
	get_parent().add_child.call_deferred(scene)
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	s = scene.get_node("student")
	k = 宿管场景.instantiate()
	scene.add_child(k)
	# 宿管手控：AI 整场不追人，站位由测试钉死（理由见文件头）
	Director.set_control(k)
	k.global_position = Vector2(1500, 352)
	s.global_position = Vector2(1100, 352)
	await _wait(0.2)

	# —— ① 落空：400px > 90px 生效距离，按 X 不该把她定住 ——
	Input.action_press("subdue_monster")
	await get_tree().physics_frame
	Input.action_release("subdue_monster")
	await _wait(0.2)
	r["①落空"] = "宿管被束缚=%s（应 false）/ 状态「%s」" % [
		k.被束缚(), k._机器.当前()]

	# —— ② 贴身按 X（学生按键）：进僵直、刹车、收招、变色 ——
	# 控制权临时切给学生（按 X 在学生的正常状态里），按完立刻还给她 ——
	# 手控状态一恢复她就会吃键盘，所以期间不按别的键。
	Director.set_control(s)
	k.velocity.x = 0.0
	s.global_position = Vector2(1440, 352)     # 60px < 90px
	k.global_position = Vector2(1500, 352)
	await _wait(0.1)
	var 僵前色: Color = k.get_node("AnimatedSprite2D").modulate
	Input.action_press("subdue_monster")
	await get_tree().physics_frame
	Input.action_release("subdue_monster")
	await _wait(0.1)
	var 棍角 := 999.0
	if k._棍子 != null and k._棍子.points.size() >= 2:
		棍角 = k._棍子.points[1].distance_to(k._棍子.points[0])
	r["②定住"] = "状态「%s」（应 僵直）/ 水平速度 %.0f（应 0）/ 棍长 %.0f（应 %.0f）/ 变色=%s" % [
		k._机器.当前(), k.velocity.x, 棍角, k.SWING_RANGE,
		k.get_node("AnimatedSprite2D").modulate != 僵前色]

	# —— ③ 僵直中 AI 全停：状态必须钉死在「僵直」到倒计时走完 ——
	# 观察窗 0.6 秒 < 2 秒僵直：窗口内她应该一步没挪、状态没被任何东西抢走。
	var 她x := k.global_position.x
	await _wait(0.6)
	r["③僵直静止"] = "位移 %.1f（应 0）/ 仍被束缚=%s（应 true）/ 状态「%s」（应 僵直）" % [
		k.global_position.x - 她x, k.被束缚(), k._机器.当前()]

	# —— ④ 僵直中手控抢不走：控制权本来就是她的，按住方向 0.3 秒 ——
	# （手控状态下按方向键平时会走：僵直期必须拦住 —— 抢占第 ⓪ 行压过手控）
	Input.action_press("right")
	await _wait(0.3)
	Input.action_release("right")
	r["④手控抢不走"] = "僵直中按键位移 %.1f（应 0）/ 状态「%s」（应 僵直）" % [
		k.global_position.x - 她x, k._机器.当前()]

	# —— ⑤ 挥击打断：等冷却真归零，抬手到一半时束缚 ——
	# 【别写死秒数】冷却 8 秒从第一次按 X 起算，②~④ 又用掉约 1 秒——
	# 写死「等 6.5 秒」差 0.3 秒就全盘落空（第五轮就这么挂的）。
	# 照 阿姨打人自测._等冷却 的教训：直接问她本人好没好，上限 9 秒。
	Director.set_control(k)
	var 等候: float = 0.0
	while not k.束缚就绪() and 等候 < 9.0:
		await _wait(0.1)
		等候 += 0.1
	k._挥击()
	await _wait(0.2)                           # 前摇 0.35 秒，0.2 = 抬到一半
	var 打前血: int = s.血量
	s.按X束缚()
	await _wait(0.4)
	r["⑤打断挥击"] = "打断后棍阶段=%d（应 0=挥_空）/ 血量 %d（应 %d 不变）/ 被束缚=%s（应 true）" % [
		k._挥阶段, s.血量, 打前血, k.被束缚()]

	# —— ⑥ 第二次僵直结束后：自动恢复 + 冷却没好再按无效 ——
	await _wait(2.2)                           # 第二次僵直 2 秒走完
	r["⑥恢复"] = "还束缚=%s（应 false）/ 状态「%s」（应不再是僵直）/ 颜色恢复=%s" % [
		k.被束缚(), k._机器.当前(),
		k.get_node("AnimatedSprite2D").modulate == 僵前色]
	s.按X束缚()                                # 冷却刚重新起算：应打「没好」、不定住
	await _wait(0.1)
	r["⑥冷却"] = "冷却还剩 %.1f 秒（应 >0）/ 再按仍束缚=%s（应 false）" % [
		k.束缚冷却剩余(), k.被束缚()]

	# —— 收尾：控制权还给学生，删掉测试生成的宿管 ——
	Director.set_control(s)
	k.queue_free()

	print("=== 束缚技能自测 ===")
	for key in r:
		print("  %s: %s" % [key, r[key]])
	get_tree().quit(0)


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
