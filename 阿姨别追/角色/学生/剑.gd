extends Node2D
## 剑 —— 主角的攻击表现。纯代码绘制，**不画剑身**：出手就是一道扫出去的环形刀光。
##
## 照主人给的参考 GIF 第 1~15 帧（`E:\下载\huaban-3339041020.gif`）：
##   平A 不是一根横条，而是**绕角色扫一整圈**的椭圆环 ——
##   第 1 帧还只是身前一小截，第 2 帧瞬间拉满成一整圈（上边薄、下边厚、右边最厚），
##   之后环从两头退掉、碎成小粒子，第 10 帧左右收干净。
##   一下平A 约 10 帧（0.5 秒）；第二下方向相反。
##
## J = 朝前两段环形斩（第一下往下压 45°、第二下往上挑 45°），打地面那排；
## K = 朝上砍：同一套环整圈转成竖直，命中点落到头顶上方 —— 而且**关卡会让人
##     先跳起来再挥**，所以整个人是腾空攻击的（见第一关）。
## J 和 K 可以交替接：连段计数是同一套，J 打完接 K、K 打完接 J 都往下接。
## 空格跳跃键仍然是删掉的：只有 K 自带那一跳。
##
## 不读按键、不认识血条：什么时候出招、朝上还是朝前，由关卡调 `攻击(向上)`。
## 关卡每帧读 `判定中` / `命中中心` / `命中半径` 自己判打没打中。

## 出招节奏（秒）。**这三个数不存在剑身上，由关卡从 `数据/表/角色表.tres` 读出来喂进来**
## （见 `设置节奏()`）。剑是通用零件，不认识"角色表"这个概念，只认这三个数。
## 默认 0 = 还没人喂过；这时不让出招（宁可不出手，也不拿一个假默认值蒙混过去）。
var _挥 := 0.0
var _收 := 0.0
var _窗 := 0.0
var _节奏已设 := false

## 关卡在进场时调一次。挥/收 是"这一刀要多久"，窗 是"收完还能接下一刀的宽容时间"。
func 设置节奏(挥: float, 收: float, 窗: float) -> void:
	_挥 = maxf(挥, 0.001)
	_收 = maxf(收, 0.001)
	_窗 = maxf(窗, 0.0)
	_节奏已设 = true
## 环切成多少片：片越少台阶越大，越像像素。
const 片数 := 30
## 刀心：环的圆心。剑节点挂在 (7,-26)，学生碰撞是 20×44、原点在脚底，
## 所以角色正中央是学生本地 (0,-22) —— 换算到剑节点上就是 (-7, 4)。
## 两段环都围着这个点转，人物就正好站在环的正中间。
const 刀心 := Vector2(-7.0, 4.0)
## 刀光颜色：参考图是暖白，整条慢慢退成冷灰（主人不要红色）。
const 白 := Color(0.98, 0.97, 0.93)
const 冷灰 := Color(0.72, 0.76, 0.79)
const 深灰 := Color(0.50, 0.55, 0.60)

## 每段刀光的数据：
## 横 / 竖 = 环的外半径（学生本地单位，世界 = ×4）；
## 厚 = 环最厚处的厚度；向 = 1 顺时针 / -1 逆时针；
## 倾 = 整圈绕人物歪多少度（正 = 往下压、负 = 往上挑）；
## 挥 / 收 = 连击节奏；命 = 刀光活多久。
const 段表 := [
	# 第一下平A：以人物为中心，整圈往下压 45°。
	{ "横": 28.0, "竖": 12.0, "厚": 6.5, "向": 1.0, "倾": 45.0, "挥": 0.12, "收": 0.10, "命": 0.50 },
	# 第二下平A：反着扫，整圈往上挑 45°。
	{ "横": 31.0, "竖": 13.5, "厚": 7.2, "向": -1.0, "倾": -45.0, "挥": 0.12, "收": 0.12, "命": 0.54 },
]

## 朝上砍（K 键）：同一套环形斩，整圈转成竖直。
## **命中点用 `偏` 直接定，不按倾斜公式算** —— 因为 K 会把人送到空中排，
## 人本来就和空中怪同一高度，刀身前那一下才打得到；
## 要是还按「头顶上方」算，人升上去刀就跟着升，反而越过了怪（v1.3.8 修的 bug）。
const 上挑表 := { "横": 24.0, "竖": 14.0, "厚": 7.0, "向": -1.0, "倾": -90.0,
	"偏": Vector2(22.0, 6.0),
	"挥": 0.12, "收": 0.10, "命": 0.48 }

## 1 = 朝右，-1 = 朝左。关卡每帧按移动方向写进来。
var 朝向 := 1

## 这一刀打中过东西没有。关卡结算一次就调 `标记命中()`，一刀只打一下。
var 本段已命中 := false

var _连段 := 0           # 0 = 没在连；1 / 2 = 刚打完第几段（只对朝前连击有意义）
var _阶段 := 0           # 0 待机 / 1 挥 / 2 收 / 3 连击窗
var _计时 := 0.0
var _缓冲 := false       # 挥 / 收途中又按了攻击
var _缓冲向上 := false   # 缓冲的那一刀是朝上还是朝前
var _缓冲双押 := false   # 缓冲的那一刀是不是双押
var _出招朝向 := 1
## 这一刀用的是哪张表（朝前连击 / 朝上砍）。节奏和半径读它。
var _表: Dictionary = 段表[0]
## 这一刀同时要算的表：普通一刀一张；**双押两张**（上挑 + 平砍，各打一排）。
var _表们: Array = [段表[0]]
## 这一刀里每个命中圆打中过没有（双押两个圆各算各的）。
var _圆中: Array = [false]
## 这一刀是不是双押（两张表）。关卡用它把「下排那个圆」拉回真实地面高度 ——
## 因为双押时人被抬到空中排，两个圆会一起升高，下排那个得掰回去。
var 双押中 := false
## 场上的刀光：见 `_造光()`。
var _光: Array = []
## 刀光崩下来的小方块粒子：{位, 速, 边长, 寿, 命, 旋, 角, 型}。
var _粒: Array = []
const 粒上限 := 80


func _process(delta: float) -> void:
	if _阶段 == 1:
		_计时 += delta
		if _计时 >= _挥:
			if _缓冲:
				_开(_缓冲向上, _缓冲双押)
			else:
				_阶段 = 2
				_计时 = 0.0
	elif _阶段 == 2:
		# 收招途中又按了攻击：直接接下一刀，连击才跟手。
		if _缓冲:
			_开(_缓冲向上, _缓冲双押)
		else:
			_计时 += delta
			if _计时 >= _收:
				_阶段 = 3
				_计时 = _窗
	elif _阶段 == 3:
		_计时 -= delta
		if _计时 <= 0.0:
			_阶段 = 0
			_连段 = 0

	for i in range(_光.size() - 1, -1, -1):
		_光[i]["寿"] = float(_光[i]["寿"]) - delta
		if float(_光[i]["寿"]) <= 0.0:
			_光.remove_at(i)

	# 刀光后半段开始掉碎块；粒子自己往外飘、慢慢淡掉，刀光就不会一刀切地消失。
	for 光 in _光:
		_撒粒(光)
	for i in range(_粒.size() - 1, -1, -1):
		var 颗: Dictionary = _粒[i]
		var 寿 := float(颗["寿"]) - delta
		颗["寿"] = 寿
		if 寿 <= 0.0:
			_粒.remove_at(i)
			continue
		颗["位"] = (颗["位"] as Vector2) + (颗["速"] as Vector2) * delta
		颗["速"] = (颗["速"] as Vector2) * (1.0 - 2.6 * delta)
		颗["角"] = float(颗["角"]) + float(颗["旋"]) * delta
	queue_redraw()


## 出招。`向上` = 这一刀朝上（打空中排），false = 朝前平砍（打地面排）。
## `双押` = 上下两排同时打（喵斯的双押 Note）：一张上挑表 + 一张平砍表一起出。
## 出招时机不由剑判断，由关卡按 J / K 喊。
func 攻击(向上: bool = false, 双押: bool = false) -> void:
	if not _节奏已设:
		push_error("剑：出招节奏还没设置（关卡进场要先调 设置节奏()）")
		return
	if _阶段 == 0 or _阶段 == 3:
		_开(向上, 双押)
	else:
		_缓冲 = true
		_缓冲向上 = 向上
		_缓冲双押 = 双押


## 刀刃正在扫：「挥」的那一小段时间才算数。
func 判定中() -> bool:
	return _阶段 == 1


## 这一刀的命中圆（世界坐标）。普通一刀只有一个；**双押有两个**（上排一个、下排一个）。
## 每个圆自带 `已中`：关卡打中一个就置 true，同一个圆一刀只算一次。
func 命中圆们() -> Array:
	var 缩放 := absf(get_global_transform().get_scale().x)
	var 圆们: Array = []
	for i in _表们.size():
		圆们.append({
			"中": _圆心(_表们[i]),
			"半": float(_表们[i]["横"]) * 0.62 * 缩放,
			"号": i,
			"已中": bool(_圆中[i]) if i < _圆中.size() else false,
		})
	return 圆们


## 这个圆打中了：记下来，同一个圆一刀只算一次（双押两个圆各算一次）。
func 标记圆(号: int) -> void:
	if 号 >= 0 and 号 < _圆中.size():
		_圆中[号] = true
	本段已命中 = true


## 刀光的命中圆（世界坐标）：关卡拿它和怪的受击圆比距离。
## 环形斩：圆就在环上偏前那一块，半径按环的六成算。
func 命中中心() -> Vector2:
	return _圆心(_当前表())


## 一张表对应的圆心。
## 有 `偏` 就用它当本地偏移（不参与旋转）；没有就按「环歪了多少度」把命中点转过去。
func _圆心(表: Dictionary) -> Vector2:
	var 点: Vector2
	if 表.has("偏"):
		var 偏: Vector2 = 表["偏"]
		点 = 刀心 + 偏
	else:
		var 倾 := deg_to_rad(float(表.get("倾", 0.0)) * float(_出招朝向))
		点 = 刀心 + Vector2(float(表["横"]) * 0.95, float(表["竖"]) * 0.45).rotated(倾)
	点.x *= float(_出招朝向)
	return to_global(点)


func 命中半径() -> float:
	var 缩放 := absf(get_global_transform().get_scale().x)
	return float(_当前表()["横"]) * 0.62 * 缩放


## 一刀只算一次：关卡打中之后调它。
func 标记命中() -> void:
	本段已命中 = true


## 当前这一刀用的是哪张表。
func _当前表() -> Dictionary:
	return _表


## 起一刀。朝前走两段连击（1↔2 循环），朝上用单独那一张上挑表。
## **朝上不打断连段计数**：J 打完接 K、K 打完接 J，都能接着往下连（交替使用）。
## `双押` = 两张表一起出：一上一下，两排各打一个圆。
func _开(向上: bool, 双押: bool = false) -> void:
	_阶段 = 1
	_计时 = 0.0
	_缓冲 = false
	_出招朝向 = 朝向
	本段已命中 = false
	_表们 = []
	if 向上:
		_表们.append(上挑表)
	else:
		_连段 = _连段 % 段表.size() + 1
		_表们.append(段表[_连段 - 1])
	if 双押:
		_表们.append(段表[0] if 向上 else 上挑表)
	_表 = _表们[0]
	双押中 = _表们.size() > 1
	_圆中 = []
	for i in _表们.size():
		_圆中.append(false)
	for 表 in _表们:
		_光.append(_造光(表))


func _造光(表: Dictionary) -> Dictionary:
	var 光 := {
		"横": float(表.get("横", 0.0)), "竖": float(表.get("竖", 0.0)),
		"厚": float(表.get("厚", 0.0)), "向": float(表.get("向", 1.0)),
		"倾": float(表.get("倾", 0.0)),
		"命": float(表.get("命", 0.25)), "寿": float(表.get("命", 0.25)),
		"朝": 朝向,
	}
	# 每一片自己的崩解时刻：照参考图「上半圈先没、下半圈最后散」。
	var 片: Array = []
	for i in 片数:
		var a := TAU * float(i) / float(片数)
		片.append({
			"崩": 0.24 + 0.50 * clampf((sin(a) + 1.0) * 0.5, 0.0, 1.0) + randf() * 0.07,
			"散": randf_range(0.3, 2.6),
			"飘": randf_range(-1.6, 1.6),
		})
	光["片"] = 片
	return 光


func _draw() -> void:
	for 光 in _光:
		var p := 1.0 - float(光["寿"]) / maxf(float(光["命"]), 0.001)
		var 朝 := float(光["朝"])
		# 以人物为中心转：第一下往下压 45°、第二下往上挑 45°。
		draw_set_transform(刀心, deg_to_rad(float(光["倾"]) * 朝), Vector2(朝, 1.0))
		_画环(光, p)
	# 粒子已经按刀光朝向摆好坐标了，这里恢复成不镜像再画。
	for 颗 in _粒:
		var k := clampf(float(颗["寿"]) / maxf(float(颗["命"]), 0.001), 0.0, 1.0)
		if k <= 0.0:
			continue
		var 型 := String(颗.get("型", "块"))
		var 位 := 颗["位"] as Vector2
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var 色 := Color(白.r, 白.g, 白.b, k)
		if 型 == "线":
			# 火花：顺着飞出去的方向拉成一根短线。
			var 向 := (颗["速"] as Vector2).normalized() * float(颗["边长"]) * 2.6
			draw_line(位, 位 + 向, 色, 1.0, true)
			continue
		var 边 := float(颗["边长"]) * (0.4 + 0.6 * k)
		draw_set_transform(位, float(颗["角"]), Vector2.ONE)
		draw_rect(Rect2(Vector2(-边, -边), Vector2(边 * 2.0, 边 * 2.0)), 色, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 环形斩：把整圈切成 片数 段四边形来画。
## 外椭圆 = (横, 竖)；厚度按角度变 —— 环头（右边）最厚、扫过的尾巴收细；
## 整圈在 0.12 的寿命里从「身前一小截」拉满，之后逐片崩解、褪成冷灰。
func _画环(光: Dictionary, p: float) -> void:
	var 片: Array = 光["片"]
	var 向 := float(光["向"])
	# 张开：p 的 0~0.22 里，弧长从 0.16 圈涨到整圈。
	var 张 := clampf(p / 0.22, 0.0, 1.0)
	var 跨 := TAU * (0.16 + 0.84 * _缓(张))
	var 横 := float(光["横"]) * (0.55 + 0.45 * 张)
	var 竖 := float(光["竖"]) * (0.55 + 0.45 * 张)
	var 厚 := float(光["厚"]) * (0.75 + 0.25 * 张)
	# 整圈退色：前 35% 纯白，之后往冷灰走。
	var 淡 := 1.0 if p < 0.35 else pow((1.0 - p) / 0.65, 1.35)
	var 冷 := clampf((p - 0.25) / 0.55, 0.0, 1.0)
	var 基色 := 白.lerp(冷灰, 冷 * 0.8)
	for i in 片数:
		var t0 := float(i) / float(片数)
		var t1 := float(i + 1) / float(片数)
		# 弧段还没张开到这儿，就不画。
		if t0 * TAU > 跨:
			break
		var 段: Dictionary = 片[i]
		var k := 0.0
		var 崩 := float(段["崩"])
		if p > 崩:
			k = clampf((p - 崩) / maxf(1.0 - 崩, 0.001), 0.0, 1.0)
		if k >= 1.0:
			continue
		var a0 := 向 * TAU * t0
		var a1 := 向 * TAU * t1
		var w0 := 厚 * _环厚(t0)
		var w1 := 厚 * _环厚(t1)
		w0 *= 1.0 - 0.7 * k
		w1 *= 1.0 - 0.7 * k
		var 外0 := Vector2(cos(a0) * 横, sin(a0) * 竖)
		var 外1 := Vector2(cos(a1) * 横, sin(a1) * 竖)
		var 内0 := _内点(a0, 横, 竖, w0)
		var 内1 := _内点(a1, 横, 竖, w1)
		var 散 := float(段["散"]) * k * k
		var 飘 := float(段["飘"]) * k * k
		var 偏 := Vector2(0.0, 飘)
		外0 += 偏 + (外0 - Vector2.ZERO).normalized() * 散
		外1 += 偏 + (外1 - Vector2.ZERO).normalized() * 散
		内0 += 偏 + (内0 - Vector2.ZERO).normalized() * 散
		内1 += 偏 + (内1 - Vector2.ZERO).normalized() * 散
		var 透 := 淡 * (1.0 - k) * minf(1.0, p / 0.03)
		if 透 <= 0.01:
			continue
		# 这一片越靠尾巴越暗：环头白热、尾巴压深。
		var 片色 := 基色.lerp(深灰, clampf(t0 * 0.5 + k * 0.4, 0.0, 1.0) * 0.55)
		var 面 := PackedVector2Array([外0, 外1, 内1, 内0])
		draw_colored_polygon(面, Color(片色.r, 片色.g, 片色.b, 透))


## 环在 t（0=head 1=尾）处的相对厚度：
## 参考图里环是「上边细、下边厚、右边收成圆头」——不是一圈等厚。
func _环厚(t: float) -> float:
	var a := TAU * t
	var 竖着 := 0.26 + 0.74 * pow(clampf((sin(a) + 1.0) * 0.5, 0.0, 1.0), 0.7)
	var 右头 := 1.0 + 0.12 * maxf(cos(a), 0.0)
	return 竖着 * 右头


## 内弧上的点：外椭圆按厚度往里缩。
func _内点(a: float, 横: float, 竖: float, w: float) -> Vector2:
	return Vector2(cos(a) * maxf(横 - w, 0.5), sin(a) * maxf(竖 - w, 0.5))


## 刀光后半段沿整条掉碎块：从环上往法线外飞。
func _撒粒(光: Dictionary) -> void:
	if _粒.size() >= 粒上限:
		return
	var p := 1.0 - float(光["寿"]) / maxf(float(光["命"]), 0.001)
	if p < 0.26 or p > 0.95:
		return
	# 粒子少一点：环崩开时一帧最多一颗，别糊成一片。
	if randf() < 0.45:
		_撒环粒(光, p)


## 环形斩的碎块：挑一片还在的环段，从它的边沿往外崩。
func _撒环粒(光: Dictionary, p: float) -> void:
	var 朝 := float(光["朝"])
	var 向 := float(光["向"])
	var 张 := clampf(p / 0.22, 0.0, 1.0)
	var 跨 := TAU * (0.16 + 0.84 * _缓(张))
	var t := randf() * minf(1.0, 跨 / TAU)
	var 横 := float(光["横"]) * (0.55 + 0.45 * 张)
	var 竖 := float(光["竖"]) * (0.55 + 0.45 * 张)
	var a := 向 * TAU * t
	var 位 := Vector2(cos(a) * 横, sin(a) * 竖)
	var 法线 := Vector2(cos(a) / maxf(横, 0.5), sin(a) / maxf(竖, 0.5)).normalized()
	法线.x *= 朝
	位.x *= 朝
	var 寿 := randf_range(0.18, 0.36)
	# 两成是火花（短线），其余是碎块。
	var 火花 := randf() < 0.22
	_粒.append({
		"型": "线" if 火花 else "块",
		"位": 刀心 + 位,
		"速": 法线 * randf_range(26.0, 62.0) + Vector2(0.0, -8.0),
		"边长": randf_range(0.4, 0.8) if 火花 else randf_range(0.7, 1.7),
		"旋": randf_range(-5.0, 5.0), "角": 0.0,
		"寿": 寿, "命": 寿,
	})


## 缓出曲线：0→1 时先快后慢，环「唰」一下拉满靠它。
func _缓(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)
