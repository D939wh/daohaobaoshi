extends Node
## 出口判赢自测 —— 「谁进门口判定区算赢」这一条的专门回归。
##
## 【为什么单独开一份】`钥匙锁口自测` 的 ⑩ 只把瘫子**瞬移**进区：能证明掩码认瘫痪层，
## 证明不了玩家真会干的两件事 —— **把瘫掉的队友扔进去**、**扛着队友走出去**。
## 那份测的是「钥匙 → 门 → 判定区」这条链，这份只盯「判赢口径」一件事。
##
## 验收口径（主人 2026-11-13 定）：队友就是学生，**站着跑出去 / 瘫着蹭出去 /
## 被扔进去 / 被扛进去放下**，四种一样算他自己赢，各记各的账。
##
## 用法：Godot --headless --path . res://场景/测试/出口判赢自测.tscn

## 当前主场景（关卡4）。出口在 (2365, 354)，判定区 120×96 覆盖 x 2305~2425、y 258~354
const 关卡 := "res://场景/测试/主场景4.tscn"
const 学生场景 := preload("res://角色/学生/student.tscn")
const 规则 := preload("res://数据/通用规则.gd")

var r: Dictionary = {}
var 通过数: int = 0
var 失败数: int = 0

var 图
var 出口
var 生


func _ready() -> void:
	图 = load(关卡).instantiate()
	add_child(图)
	await _等(120)
	# 剧情判定区留着会召唤阿姨出来搅局，本测不测剧情
	var 判 = 图.get_node_or_null("判定区")
	if 判 != null:
		判.已触发 = true
	出口 = Director.thing("4-出口")
	生 = 图.get_node("student")
	Director.set_control(生)

	_记("⓪ 出口节点建出来了", 出口 != null)
	if 出口 == null:
		_收尾()
		return
	_记("⓪ 出口的掩码认「角色层 + 瘫痪层」", 出口.collision_mask == 规则.场上有个人)

	# ── ① 门没真解锁：站在判定区里也不算赢 ──
	生.global_position = Vector2(2365, 354)
	await _等(40)
	_记("① 门没解锁时，人站在判定区里不算赢", Match.escaped.size() == 0)
	_记("① 也不算激活（出口在等门）", not 出口._启用中)

	# ── ② 解锁后出口才生效，且不补判「刚才站过的人」 ──
	生.global_position = Vector2(2200, 354)      # 先挪出区，把两件事分开测
	await _等(20)
	图.get_node("Door4").on_report("unlock", {})
	await _等(20)
	_记("② 门被真解锁后出口激活", 出口._启用中)
	_记("② 人不在区里就不赢（不是一解锁全场通关）", Match.escaped.size() == 0)

	# ── ③ 真人操控的学生自己走进去 ──
	Input.action_press("right")
	for i in 180:
		await get_tree().physics_frame
		if 生.global_position.x > 2340.0 or 生.已逃出:
			break
	Input.action_release("right")
	await _等(20)
	_记("③ 自己走进去算赢", Match.escaped.has(生))
	_记("③ 赢的人进「已逃出」状态", 生._机器.当前() == "已逃出")

	# ── ④ 队友被打瘫（换到瘫痪层）→ 被扔进判定区 ──
	# 【2026-11-15】瘫了不再当场判死：只有「楼里只剩他一个」才算输。
	# 这时真人已经逃出去了（不在场），场上只剩一个陪练 —— 必须补一个站着的队友，
	# 否则 s2 一瘫就被判输、结算盖屏，后面几条全测不动。
	var 陪练 = 学生场景.instantiate()
	图.add_child(陪练)
	陪练.global_position = Vector2(2100, 354)
	await _等(20)

	var s2 = 学生场景.instantiate()
	图.add_child(s2)
	s2.global_position = Vector2(2200, 354)
	await _等(20)
	s2.被打中()
	await _等(2)
	s2.被打中()
	await _等(20)
	_记("④ 挨两棍后真的瘫了（层换成「角色 + 瘫痪」）",
		s2.瘫痪 and s2.collision_layer == s2.瘫痪碰撞层)
	_记("④ 场上有两个人，瘫着也不判输（账本没记他死）", not Match.is_dead(s2))
	# 摆到门外侧朝右扔，落点在区里（2305~2425）
	s2.global_position = Vector2(2290, 354)
	s2.velocity = Vector2.ZERO
	await _等(20)
	var 扔前: int = Match.escaped.size()
	s2.抛出去(1.0, 90.0, 354.0)
	await _等(70)
	_记("④ 被扔进判定区的瘫队友算赢（记在他自己名下）", Match.escaped.has(s2))
	_记("④ 一次只记他一个（没顺带把扔的人算赢）", Match.escaped.size() == 扔前 + 1)

	# ── ⑤ 另一个瘫子被队友扛进判定区、放下 ──
	var s3 = 学生场景.instantiate()
	图.add_child(s3)
	s3.global_position = Vector2(2200, 354)
	await _等(20)
	s3.被打中()
	await _等(2)
	s3.被打中()
	await _等(20)

	var 搬运工 = 学生场景.instantiate()
	图.add_child(搬运工)
	搬运工.global_position = Vector2(2200, 354)
	await _等(20)
	搬运工.扛起同学(s3)
	await _等(10)
	_记("⑤ 瘫队友被扛起来了（进「被搬运」）", s3._机器.当前() == "被搬运")

	搬运工.global_position = Vector2(2365, 354)   # 扛进判定区
	await _等(20)
	搬运工.放下同学()
	await _等(30)
	_记("⑤ 被扛进判定区、放下也算赢", Match.escaped.has(s3))
	_记("⑤ 搬运工自己也站进了区，一起赢（各记各的）", Match.escaped.has(搬运工))

	# ── ⑥ 重复进区不重复记账 ──
	var 之前的账: int = Match.escaped.size()
	s3.global_position = Vector2(2200, 354)
	await _等(20)
	s3.global_position = Vector2(2365, 354)
	await _等(30)
	_记("⑥ 同一个人再进一次不会记第二次", Match.escaped.size() == 之前的账)

	# ── ⑦ 不是学生的东西站进来不算 ──
	var 假人 := StaticBody2D.new()
	假人.name = "假宿管"
	var 形 := CollisionShape2D.new()
	var 矩 := RectangleShape2D.new()
	矩.size = Vector2(28, 50)
	形.shape = 矩
	假人.add_child(形)
	假人.collision_layer = 规则.层_角色   # 第 6 层「角色」：和真人一样站在场上，但它不在 student 组
	假人.collision_mask = 0
	图.add_child(假人)
	假人.global_position = Vector2(2365, 354)
	await _等(30)
	_记("⑦ 不在 student 组的东西站在区里不算赢",
		not Match.escaped.has(假人) and Match.escaped.size() == 之前的账)

	_收尾()


func _记(项: String, 通过: bool) -> void:
	r[项] = "✅" if 通过 else "❌"
	if 通过:
		通过数 += 1
	else:
		失败数 += 1


func _收尾() -> void:
	print("=== 出口判赢自测 ===")
	for key in r:
		print("  %s: %s" % [key, r[key]])
	print("=== 通过 %d 项 / 失败 %d 项 ===" % [通过数, 失败数])
	get_tree().quit(0)


func _等(帧: int) -> void:
	for i in 帧:
		await get_tree().physics_frame
