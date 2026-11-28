extends Node2D
## 第一关 · 走与跳的教程 + 跑酷追击（和开始界面同一块背景）
##
## 【为什么是单独一张场景】开始界面只负责「开始 / 设置 / 退出」和那根吊绳。
## 玩家点了开始、绳子断了、木板掉下去，就换到这张图里来 ——
## 教程是关卡自己的事，不挤在开始界面的脚本里（主人 2026-11-28 要求）。
##
## 【画面为什么和开始界面一样】同样的灰底渐变、同样的 DI 地砖（y=700、1280 一块）、
## 同样 4 倍大小的主角、同样站在 (980, 580)。第一帧的镜头摆在 (640,360)，
## 正好等于「没有镜头」时看到的 1280×720，所以换场那一帧画面是连着的。
## 地砖相位从开始界面接过来（root meta `tile_phase`），地面纹路也不跳。
##
## 【流程（2026-11-29 主人定）】
## ① 进图先不给键盘：主角自己往前跑（260，和开始界面地砖滚动同速），
##    两条提示在左边空白处依次浮出 —— 先「移动 A / D 或 ← / →」，再「跳跃 空格」。
## ② 提示不会自己消失。玩家第一次按 A / D / ← / → / 空格 才「接管」：
##    键盘交还给玩家，提示开始淡出。
## ③ 提示淡出的同时画面开始震，震一会儿慢慢收掉；
##    同一刻怪物一号从后面压上来，跑酷开始。
## ④ 跑道不是真无限：A = 980，B = A + 5120；人和怪跑到 B 就一起绕回 A。
##    地砖每 1280 重复一次，5120 = 4 块砖，所以绕回那一帧画面一模一样，看不出来。
## ⑤ 被怪物撞到不算失败到底：撞满 3 次，怪物消失、镜头当场锁住，
##    屏幕正中开一扇通往下一关的门；人走进门就算这一关过了
##    （主人 2026-11-29 定）。前两次被撞仍然回 A 重跑。
##
## 【数值从哪来】走 / 跳全部读 `student.gd` 的常数，再按 4 倍尺度换算：
## 200×4=800、重力 200×4=800、跳速 -180×4=-720 —— 主人调 student.gd 一处，
## 第一关自动跟着变。手感也照 student.gd：轻点空格小跳（JUMP_CUT）、按住跳满、
## 顶点悬停、土狼时间、跳跃预输入，规则逐条搬过来。
##
## 【换场】开始界面点「开始」走 `MapManager.切到("第一关")`；本关自己不写
## change_scene_to_file。所有地图的登记与切换都在 `单例/地图管理.gd`。

const 字体 := preload("res://素材/字体/ZCOOLKuaiLe.ttf")

## 提示文字的颜色和描边，跟着开始界面的菜单字走（暖白 + 深褐描边）。
const 字色 := Color(1, 0.93, 0.75, 1)
const 描边色 := Color(0.08, 0.06, 0.05, 1)

## 走 / 跳手感：不另写一套，直接读正式角色 student.gd 里的常数，
## 再按第一关的 4 倍尺度换算（角色、地砖、背景都是 4 倍大，速度也要跟着 ×4，
## 比例才和正式关卡一致）。主人以后调 student.gd 一处，第一关自动跟着变。
const 学生参数 := preload("res://角色/学生/student.gd")
const 尺度 := 4.0

## 怪物一号：黑色液体人形，从后面追上来。皮 / 规则分开，见 角色/怪物一号/。
const 怪物场景 := preload("res://角色/怪物一号/怪物一号.tscn")

## 下一关的门：被撞满 3 次之后开在屏幕正中。图是 192×288 像素（门.tscn 里
## 缩到 1/3 才显示成 64×96），第一关是 4 倍尺度，这里按原始像素 1:1 摆。
const 门图 := preload("res://素材/场景/美术/切块/门_美术_64x96.png")
## 物理层：门只认「场上有个人」（站着的 + 瘫在地上的）。
const 规则 := preload("res://数据/通用规则.gd")

## 被怪物撞满几次，下一关的门就出现（主人 2026-11-29 定：3 次）。
const 被抓上限 := 3

## 还没接管键盘时，主角自己往前跑的速度。
## 和开始界面地砖的左滚速度一样（260）：换场后世界接上同一口气，不像突然起步。
const 自动跑速 := 260.0

## 跑酷循环：A = 出生点 (980)，B = A + 5120。
## 5120 必须是地砖宽 1280 的整数倍，绕回时地面图案才对得上、看不出接缝。
const 出生x := 980.0
const 循环长 := 5120.0
const 地砖宽 := 1280.0
const 地砖数 := 7

## 镜头：人站在 980 时镜头中心放在 640，画面和「没有镜头」完全一样。
## 只跟 x 不跟 y —— 跳起来时地面不能跟着上下晃。
const 镜头偏移X := -340.0
const 镜头Y := 360.0

var 走速: float
var 加速: float
var 摩擦: float
var 重力: float
var 跳速: float
var 悬停带宽: float

@onready var _学生: CharacterBody2D = $学生
@onready var _外观: Node2D = $学生/主角外观
@onready var _影子: Sprite2D = $落地影
@onready var _地砖: Array[Sprite2D] = [$地砖1, $地砖2]
@onready var _教程组: Control = $教程层/教程组
@onready var _镜头: Camera2D = $镜头

## 教程讲完没有。没讲完不接管键盘。
var _教程好了 := false
## 玩家在教程放完之前就按了键：记着，等字到齐立刻接管。
var _待接管 := false
## 键盘已经交给玩家（只交一次）。
var _已接管 := false
## 身体听不听键盘。教程期间 false，接管后 true。
var _可操作 := false
## 跑酷已经开始：怪物出来了，提示在淡出。
var _追击中 := false
## 提示的两行，接管时一起淡出。
var _行走行: Control = null
var _跳行: Control = null
## 怪物一号。生成后挂在关卡里，绕圈时跟着人一起挪。
var _怪物: CharacterBody2D = null
## 地砖图案的相位（一块砖的中心 x）。从开始界面接过来，接不上就用 640。
var _相位 := 640.0
## 抓到一次之后短暂免疫，避免同一帧反复重置。
var _被抓好 := false
## 这一帧刚绕过圈 / 刚被重置过：物理插值要重置，不然镜头会从 B 滑回 A。
var _刚绕圈 := false

## 被怪物撞了几次。撞满 `被抓上限` 就开下一关的门。
var _被抓次数 := 0
## 镜头锁死：门出现之后镜头不再跟人，人才走得到屏幕中间那扇门。
var _镜头锁死 := false
## 锁死时镜头中心的 x（= 撞到那一刻的画面中心）。
var _锁镜x := 0.0
## 下一关的门（撞满 3 次才建）。不为空 = 门已经出现，A/B 循环停掉。
var _门: Node2D = null
## 人已经进门：这一关过了，别再重复开门/换场。
var _已过关 := false

# ── 跳跃手感记忆（规则照抄 student.gd，数值也读它） ──────────
var _土狼 := 0.0      ## 离开地面后还能起跳的宽限时间（土狼时间）
var _缓冲 := 0.0      ## 落地前按了跳，落地那一瞬立刻起跳（跳跃预输入）
var _悬停 := 0.0      ## 到顶点后短暂定格
var _快落 := false    ## 悬停结束后进入加速下落

# ── 震屏 ─────────────────────────────────────────────────────
var _震幅 := 0.0
var _震时 := 0.0
var _震总 := 0.0


func _ready() -> void:
	_读手感()
	_读相位()
	_摆地砖()
	_学生.add_to_group("student")
	_外观.调试力度 = 0.0            # 跑动交给真实速度，不再用「原地跑」的假力度
	_外观.参考速度 = 自动跑速        # 接管前跑 260，动画正好满速
	_镜头.position = Vector2(_学生.position.x + 镜头偏移X, 镜头Y)
	_教()


## 把 student.gd 的常数按第一关的尺度换算出来；不再在本文件里另存一份数值。
func _读手感() -> void:
	走速 = 学生参数.SPEED * 尺度
	加速 = 学生参数.ACCEL * 尺度
	摩擦 = 学生参数.FRICTION * 尺度
	重力 = 学生参数.GRAVITY * 尺度
	跳速 = 学生参数.JUMP_VELOCITY * 尺度
	悬停带宽 = 学生参数.HANG_VY_BAND * 尺度


## 接上开始界面停住时的地砖相位：换场那一帧地面纹路不能跳。
## 直接跑这张图（没经过开始界面）时没有这个相位，就按场景里摆好的 640。
## meta 的键只能用 ASCII（中文会报 Invalid metadata identifier），所以叫 tile_phase。
func _读相位() -> void:
	var 根 := get_tree().root
	if 根.has_meta("tile_phase"):
		_相位 = float(根.get_meta("tile_phase"))
		根.remove_meta("tile_phase")
	else:
		_相位 = 640.0


## 铺地砖：从相位起，按 1280 一块铺满「A 到 B 再加两边余量」这一条。
## 地砖是静止的，动的是镜头；绕回时镜头瞬移 5120，正好落回同样的图案上。
func _摆地砖() -> void:
	while _地砖.size() < 地砖数:
		var 砖 := _地砖[0].duplicate() as Sprite2D
		砖.z_index = -1
		add_child(砖)
		_地砖.append(砖)
	var 起 := floorf((0.0 - _相位) / 地砖宽) * 地砖宽 + _相位
	for i in _地砖.size():
		_地砖[i].position.x = 起 + i * 地砖宽


func _physics_process(delta: float) -> void:
	var 在地 := _学生.is_on_floor()

	# 重力：上升用正常重力；到顶点先悬停一下，悬停结束才进入加速下落
	# （规则和 student.gd 一模一样，只是数值按 4 倍尺度换算）。
	if not 在地:
		if _悬停 > 0.0:
			_悬停 = maxf(_悬停 - delta, 0.0)
			if _悬停 <= 0.0:
				_快落 = true
		elif absf(_学生.velocity.y) < 悬停带宽 and not _快落:
			_悬停 = 学生参数.HANG_TIME
		else:
			var 下落倍: float = 学生参数.FALL_GRAVITY_MULT if _快落 else 1.0
			_学生.velocity.y += 重力 * 下落倍 * delta
	else:
		_快落 = false

	# 土狼时间：刚走出平台也能跳；缓冲：落地前按的跳，落地立刻兑现。
	_土狼 = 学生参数.COYOTE_TIME if 在地 else maxf(_土狼 - delta, 0.0)

	if not _已接管:
		# ① 还没把身体交给键盘：自己往前跑，读输入只用来「叫醒」。
		if not _待接管 and _按键刚按():
			_待接管 = true
		if _教程好了 and _待接管:
			_接管()
		_学生.velocity.x = 自动跑速
		_缓冲 = 0.0
	elif _可操作:
		var 横 := Input.get_axis("left", "right")
		if absf(横) > 0.01:
			_学生.velocity.x = move_toward(_学生.velocity.x, 横 * 走速, 加速 * delta)
		else:
			_学生.velocity.x = move_toward(_学生.velocity.x, 0.0, 摩擦 * delta)
		_缓冲 = 学生参数.JUMP_BUFFER if Input.is_action_just_pressed("jump") \
			else maxf(_缓冲 - delta, 0.0)
		if _缓冲 > 0.0 and _土狼 > 0.0:
			_学生.velocity.y = 跳速
			_缓冲 = 0.0
			_土狼 = 0.0
			_悬停 = 0.0
			_快落 = false
		# 松手小跳：按住才跳满，轻点只跳一小截。
		if Input.is_action_just_released("jump") and _学生.velocity.y < 0.0:
			_学生.velocity.y *= 学生参数.JUMP_CUT
	else:
		_学生.velocity.x = move_toward(_学生.velocity.x, 0.0, 摩擦 * delta)
		_缓冲 = 0.0

	_学生.move_and_slide()
	_绕圈()
	_影子.position.x = _学生.position.x
	_查抓()
	_跟镜头(delta)
	if _刚绕圈:
		_刚绕圈 = false
		_重置插值()


## 玩家第一次按了「移动或跳」：把身体交还给键盘，提示淡出、画面开震、怪物上来。
func _接管() -> void:
	if _已接管:
		return
	_已接管 = true
	_可操作 = true
	_外观.参考速度 = 走速
	_震(14.0, 1.1)                  # 提示开始消失的那一刻开始震
	if _行走行 != null:
		_淡出(_行走行)
	if _跳行 != null:
		_淡出(_跳行)
	_追击()


## 跑酷开始：怪物一号从后面出场。怪物速度比人慢一点 ——
## 一直往前跑就甩得掉，停下来 / 往回走才会被贴上。
func _追击() -> void:
	if _追击中:
		return
	_追击中 = true
	if _怪物 != null and is_instance_valid(_怪物):
		return
	_怪物 = 怪物场景.instantiate()
	_怪物.position = Vector2(_学生.position.x - 1150.0, 560.0)
	_怪物.目标 = _学生
	_怪物.速度 = 走速 * 0.96
	add_child(_怪物)


## A / B 循环：人跑到 B 就从 A 接着跑，往回走出 A 就从 B 接着跑。
## 怪物跟人一起挪同样的距离，所以它和人的相对位置不变，追势不会断。
## 门出现之后循环停掉：人要能一路往左走进屏幕中间那扇门，不能再被绕回 B。
func _绕圈() -> void:
	if _门 != null:
		return
	if _学生.position.x >= 出生x + 循环长:
		_挪(-循环长)
	elif _学生.position.x < 出生x:
		_挪(循环长)


func _挪(量: float) -> void:
	_刚绕圈 = true
	_学生.position.x += 量
	if _怪物 != null and is_instance_valid(_怪物):
		_怪物.position.x += 量


## 怪物贴上来了：画面猛震一下，人和怪一起回到 A 点重跑。
## （这一段是跑酷的「失败重来」，不是场景切换，所以不换图、不盖黑。）
func _查抓() -> void:
	if _被抓好 or _怪物 == null or not is_instance_valid(_怪物):
		return
	if absf(_怪物.position.x - _学生.position.x) > 80.0:
		return
	if absf(_怪物.position.y - _学生.position.y) > 180.0:
		return                      # 跳在半空、从怪物头上过去，不算被抓
	_被抓()


func _被抓() -> void:
	_被抓好 = true
	_刚绕圈 = true
	_震(26.0, 0.7)
	_被抓次数 += 1
	if _被抓次数 >= 被抓上限:
		_开下一关的门()
		return
	_学生.position = Vector2(出生x, 580.0)
	_学生.velocity = Vector2.ZERO
	_缓冲 = 0.0
	_土狼 = 0.0
	_悬停 = 0.0
	_快落 = false
	if _怪物 != null and is_instance_valid(_怪物):
		_怪物.position = Vector2(出生x - 1150.0, 560.0)
		_怪物.velocity = Vector2.ZERO
	await get_tree().create_timer(0.8).timeout
	_被抓好 = false


## 撞满 3 次：怪物取消生成，镜头当场锁住（不再跟人），
## 屏幕正中开一扇通往下一关的门 —— 人往左走就是往门里走。
func _开下一关的门() -> void:
	if _门 != null:
		return
	# 锁在「这一刻的画面中心」：门就摆在那儿，人还站在原地（屏幕 980），往左走 340 就到门。
	_锁镜x = _学生.position.x + 镜头偏移X
	_镜头锁死 = true

	# 怪物取消生成：撞满 3 次之后不再追人，也不会再触发被抓。
	if _怪物 != null and is_instance_valid(_怪物):
		_怪物.queue_free()
	_怪物 = null

	var 图宽 := float(门图.get_width())
	var 图高 := float(门图.get_height())

	_门 = Node2D.new()
	_门.name = "下一关的门"
	_门.position = Vector2(_锁镜x, 580.0)     # 580 = 地面线，门底边贴地
	add_child(_门)

	var 板 := Sprite2D.new()
	板.texture = 门图
	板.position = Vector2(0.0, -图高 * 0.5)   # Sprite2D 居中，往上抬半个门高
	板.z_index = -1                            # 压在地砖上、人从门前走过
	_门.add_child(板)

	# 判定区 = 整扇门：人走进门的范围就算进去了，不用按键。
	var 区 := Area2D.new()
	区.collision_layer = 0
	区.collision_mask = 规则.场上有个人
	区.position = Vector2(0.0, -图高 * 0.5)
	var 形 := CollisionShape2D.new()
	var 方 := RectangleShape2D.new()
	方.size = Vector2(图宽, 图高)
	形.shape = 方
	区.add_child(形)
	区.body_entered.connect(_有人进门)
	_门.add_child(区)


## 人走进门：这一关过了。记账 + 交给「地图管理」换场。
## 目前还没有第二关的新场景，先回开始界面（换成真正的 1-2 只改这一行）。
func _有人进门(body: Node2D) -> void:
	if _已过关:
		return
	if not body.is_in_group("student"):
		return
	_已过关 = true
	_可操作 = false
	_学生.velocity = Vector2.ZERO
	Levels.完成关卡("1-1")
	MapManager.切到("开始界面", 0.9)


## 镜头只跟 x；y 固定在 360，跳起来时地面不上下晃。
## 门出现之后镜头锁死（_锁镜x），人才走得到屏幕正中那扇门。
## 震屏叠在镜头上，幅度随时间平方衰减（先猛后轻，最后自己停）。
func _跟镜头(delta: float) -> void:
	var 抖 := Vector2.ZERO
	if _震时 > 0.0:
		_震时 = maxf(_震时 - delta, 0.0)
		var 比例 := _震时 / maxf(_震总, 0.001)
		var 强 := _震幅 * 比例 * 比例
		抖 = Vector2(randf_range(-强, 强), randf_range(-强, 强) * 0.65)
	var 中心x := _锁镜x if _镜头锁死 else _学生.position.x + 镜头偏移X
	_镜头.position = Vector2(中心x, 镜头Y) + 抖


## 绕回 / 被抓重定位之后，把物理插值的「上一帧位置」也掰过来，
## 否则渲染会把镜头从 B 平滑滑回 A，露出一条 5120 像素的拉丝。
func _重置插值() -> void:
	_学生.reset_physics_interpolation()
	_影子.reset_physics_interpolation()
	_镜头.reset_physics_interpolation()
	if _怪物 != null and is_instance_valid(_怪物):
		_怪物.reset_physics_interpolation()


func _震(幅: float, 时长: float) -> void:
	_震幅 = 幅
	_震时 = 时长
	_震总 = 时长


func _按键刚按() -> bool:
	return Input.is_action_just_pressed("left") \
		or Input.is_action_just_pressed("right") \
		or Input.is_action_just_pressed("jump")


## 教程的主线：一排接一排地浮出来。放完就停住，不自己消失；
## 玩家第一次按键才在 _接管() 里把它们淡走。
func _教() -> void:
	_行走行 = _做行(270.0, "移动", ["A", "D"], "或", ["←", "→"])
	_跳行 = _做行(342.0, "跳跃", ["空格"], "", [])
	_藏好(_行走行)
	_藏好(_跳行)
	await _浮出(_行走行, 0.15)
	await get_tree().create_timer(0.40).timeout
	await _浮出(_跳行, 0.0)
	_教程好了 = true
	if _待接管:
		_接管()


## 做一排提示：放在屏幕左半边（宽 640，居中），正好是标题和木板原来占的那片空白。
## 中文（移动 / 跳跃）+ 一串键帽；`中间` 不是空串时插在两组键之间（「或」）。
func _做行(y: float, 文字: String, 左键: Array, 中间: String, 右键: Array) -> Control:
	var 行 := Control.new()
	行.position = Vector2(0, y)
	行.size = Vector2(640, 60)
	行.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_教程组.add_child(行)

	var 盒 := HBoxContainer.new()
	盒.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	盒.alignment = BoxContainer.ALIGNMENT_CENTER
	盒.add_theme_constant_override("separation", 12)
	盒.mouse_filter = Control.MOUSE_FILTER_IGNORE
	行.add_child(盒)

	盒.add_child(_做字(文字, 36))
	for 键 in 左键:
		盒.add_child(_做键(str(键)))
	if 中间 != "":
		盒.add_child(_做字(中间, 28))
	for 键 in 右键:
		盒.add_child(_做键(str(键)))
	return 行


## 一个带描边的字（和开始界面的菜单同一套字体 / 颜色 / 投影）。
func _做字(文字: String, 字号: int) -> Label:
	var 字 := Label.new()
	字.text = 文字
	字.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	字.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	字.mouse_filter = Control.MOUSE_FILTER_IGNORE
	字.add_theme_font_override("font", 字体)
	字.add_theme_font_size_override("font_size", 字号)
	字.add_theme_color_override("font_color", 字色)
	字.add_theme_color_override("font_outline_color", 描边色)
	字.add_theme_constant_override("outline_size", 6)
	字.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	字.add_theme_constant_override("shadow_offset_x", 0)
	字.add_theme_constant_override("shadow_offset_y", 3)
	return 字


## 一个键帽：深色圆角底 + 暖色描边 + 中间一个字。
## 「空格」比字母宽一点；其余键帽一样大。
func _做键(键: String) -> Panel:
	var 板 := Panel.new()
	板.custom_minimum_size = Vector2(82 if 键 == "空格" else 50, 50)
	板.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	板.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var 底 := StyleBoxFlat.new()
	底.bg_color = Color(0.10, 0.09, 0.08, 0.90)
	底.border_color = Color(0.93, 0.78, 0.50, 0.95)
	底.set_border_width_all(2)
	底.set_corner_radius_all(8)
	底.shadow_color = Color(0, 0, 0, 0.45)
	底.shadow_size = 3
	底.shadow_offset = Vector2(0, 2)
	板.add_theme_stylebox_override("panel", 底)

	var 字 := Label.new()
	字.text = 键
	字.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	字.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	字.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	字.mouse_filter = Control.MOUSE_FILTER_IGNORE
	字.add_theme_font_override("font", 字体)
	字.add_theme_font_size_override("font_size", 26)
	字.add_theme_color_override("font_color", 字色)
	板.add_child(字)
	return 板


## 先藏起来：透明 + 往下压 26px，等轮到自己再浮上来。
func _藏好(行: Control) -> void:
	行.modulate.a = 0.0
	行.position.y += 26.0


## 浮出来：淡入 + 从下方弹回原位（BACK 曲线，看着像被轻轻托上来）。
func _浮出(行: Control, 延迟: float) -> void:
	if 延迟 > 0.0:
		await get_tree().create_timer(延迟).timeout
	var 补 := create_tween().set_parallel(true)
	补.tween_property(行, "modulate:a", 1.0, 0.26)
	补.tween_property(行, "position:y", 行.position.y - 26.0, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await 补.finished


## 淡走：玩家已经接管，提示收掉，把画面让给跑酷。
func _淡出(行: Control) -> void:
	var 补 := create_tween()
	补.tween_property(行, "modulate:a", 0.0, 0.45)
	await 补.finished
