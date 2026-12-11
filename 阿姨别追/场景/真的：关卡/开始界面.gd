extends Node2D
## 开始界面 · 视觉版：灰底、地砖左滚、主角原地跑、标题固定、绳吊菜单板。
##
## 画面三件事：
## ① 灰色渐变底 —— 衬得浅灰地砖和角色跳出来；
## ② 用第一关的 DI 地砖搭一条地面，两块拼接、一直往左循环，制造「一直往前跑」；
## ③ 主角原地跑（复用主角骨架.gd，调试力度 = 1），不接键盘、不读输入。
##
## 标题「代号」/「别追我」是一张烘焙好的图片（素材/界面/标题.png，
## 站酷快乐体 + 深色描边 + 投影 + 压叠 + 整组 -7°，离线渲染好再放进场景），
## 脚本只负责让这张图入场淡入、上移。
##
## 绳不从天上垂。露在字前的部分 = 右绳上端搭「号」顶微拱、
## 沿「号」右侧垂下趴「追」字面、出「追」底右弯收右洞板前打结；左边「别」下
## 一截短尾微左倾收左洞。背后连接段把断口穿成一条：短尾往上从标题背后
## 穿到「号」顶（背后段藏字后）。绳前段画在固定标题上面，
## 吊起挂着「开始 / 设置 / 退出」的这块板子。绳形顺直微弯，不歪七扭八。
## 标题是固定点，一动不动；绳、木板、菜单挂在「吊点」上
## 轻轻摆动，绳在字面上微微滑动，字不动绳动。木板是离线烘好的贴图
## （素材/界面/木板.png，2 倍图，场景里按 0.5 缩放显示）；
## 洞和结是脚本运行时画的小贴图，不另存素材文件。
## 菜单三行：开始（绳子被割断、吊着的木板带着菜单掉下去，无黑屏直切第一关）/
## 设置（同一块木板原地翻面，切到音效·音乐·全屏·垂直同步四个开关 + 返回）/
## 退出（关游戏）。四个开关记在 user://设置.cfg，下次打开还是上次的样子。
## 第一关是**单独一张场景**（场景/真的：关卡/第一关.tscn），教程不住在这里。

## 地砖左滚速度（像素/秒）。太快像在飞，太慢像原地踏步；260 约等于慢跑。
@export var 滚动速度: float = 260.0
## 吊组（绳 + 木板 + 菜单）入场时从下方升起的距离（像素）；标题不动
@export var 吊组入场上移: float = 36.0
## 吊组入场时长（秒）
@export var 吊组入场秒: float = 0.7

const 地砖宽 := 1280.0   ## 与 DI 地砖 region_rect 的宽度一致
const 地砖数 := 2.0      ## 两块拼接循环：一块移出屏幕，另一块正好接上

@onready var _地砖: Array[Sprite2D] = [$背景层/地砖1, $背景层/地砖2]
@onready var _悬吊: Node2D = $标题层/悬吊
@onready var _木板: Sprite2D = $标题层/悬吊/木板
@onready var _菜单组: Control = $标题层/悬吊/菜单组
@onready var _开始: Button = $标题层/悬吊/菜单组/开始
@onready var _设置: Button = $标题层/悬吊/菜单组/设置
@onready var _退出: Button = $标题层/悬吊/菜单组/退出

## 摆动：一个很软的弹簧追着一条缓慢的正弦目标走，看上去像被绳子吊着、慢半拍地晃。
var _摆时 := 0.0
var _摆角 := 0.0
var _摆速 := 0.0
## 鼠标停在某个选项上时为 true：整组定格，保持当前的倾角不再变。
var _停摆 := false
## 菜单里的三个按钮（开始 / 设置 / 退出），_ready 时扫出来。
var _菜单: Array[Button] = []

## 设置页的四个开关项；_开 里 true = 开。
const 设置项 := ["音效", "音乐", "全屏", "垂直同步"]
## 存档路径：四个开关记在 user:// 下，下次打开还是上次的样子。
const 设档 := "user://设置.cfg"
## 设置页那一块（运行时生成，和菜单组同一块板、同一位置，同一时间只显示一页）。
var _设置组: Control
## 名 → 按钮，点一下切换文字和状态。
var _设置钮: Dictionary = {}
## 当前四个开关的状态；默认音效 / 音乐 / 垂直同步开、全屏关。
var _开 := {"音效": true, "音乐": true, "全屏": false, "垂直同步": true}
## 翻面动画进行中，防止连点把两页叠在一起。
var _翻面中 := false
## 已经点了开始、绳子正在断：这时候设置 / 退出都不许再响应。
var _开始中 := false
## 吊组入场的补间。点开始时要先掐掉它，否则它和「往下掉」抢同一个 position。
var _入场补间: Tween = null


func _ready() -> void:
	_做绳子()
	_入场()
	_读设置()
	for 钮 in _菜单组.get_children():
		if not 钮 is Button:
			continue
		_菜单.append(钮)
		钮.mouse_entered.connect(_光标进.bind(钮))
		钮.mouse_exited.connect(_光标出.bind(钮))
	_准备设置()
	_对齐轴心()
	_开始.pressed.connect(_按开始)
	_设置.pressed.connect(_按设置)
	_退出.pressed.connect(_按退出)


## 按钮的缩放轴心默认在左上角，改成中心，放大的时候才不会往右下跑。
func _对齐轴心() -> void:
	await get_tree().process_frame
	_菜单组.pivot_offset = _菜单组.size * 0.5
	_设置组.pivot_offset = _设置组.size * 0.5
	for 钮 in _菜单:
		钮.pivot_offset = 钮.size * 0.5
	for 钮 in _设置钮.values():
		var 设钮 := 钮 as Button
		设钮.pivot_offset = 设钮.size * 0.5


## 鼠标停到某个选项上：整组定格在现在的倾角（不再追目标），同时把这个字点亮。
func _光标进(钮: Button) -> void:
	_停摆 = true
	_点亮(钮, true)


func _光标出(钮: Button) -> void:
	_停摆 = false
	_点亮(钮, false)


## 点亮 = 字提亮 + 按钮微微放大（轴心在中心，所以不会跑位）。
func _点亮(钮: Button, 亮: bool) -> void:
	var 色 := Color(1.45, 1.35, 1.1, 1) if 亮 else Color(1, 1, 1, 1)
	var 倍 := 1.08 if 亮 else 1.0
	var 补间 := create_tween().set_parallel(true)
	补间.tween_property(钮, "modulate", 色, 0.15)
	补间.tween_property(钮, "scale", Vector2(倍, 倍), 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 设置页：和菜单组同一块木板、同一位置，四个开关 + 返回竖着排五行。
## 按钮不写进 .tscn，跟绳子/洞/结一样在 _ready 里生成，以后改文案只动这里。
func _准备设置() -> void:
	_设置组 = Control.new()
	_设置组.name = "设置组"
	_设置组.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_设置组.position = _菜单组.position
	_设置组.size = _菜单组.size
	_设置组.visible = false
	_悬吊.add_child(_设置组)
	var 项: Array = []
	for 名 in 设置项:
		项.append(名)
	项.append("返回")
	for i in 项.size():
		var 名: String = 项[i]
		var 钮 := Button.new()
		钮.text = _行文(名)
		钮.position = Vector2(0, 8 + i * 27)
		钮.size = Vector2(190, 26)
		钮.focus_mode = Control.FOCUS_NONE
		钮.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_套样式(钮)
		if 名 == "返回":
			钮.pressed.connect(_按返回)
		else:
			钮.pressed.connect(_切换.bind(名))
		钮.mouse_entered.connect(_光标进.bind(钮))
		钮.mouse_exited.connect(_光标出.bind(钮))
		_设置组.add_child(钮)
		_设置钮[名] = 钮


## 一行的文字：返回不带状态，其余写成「音效：开」这样。
func _行文(名: String) -> String:
	if 名 == "返回":
		return "返回"
	return "%s：%s" % [名, "开" if _开[名] else "关"]


## 设置按钮的字体 / 颜色 / 描边全部照菜单按钮抄一份，看上去是同一块板上的字。
func _套样式(钮: Button) -> void:
	钮.add_theme_font_override("font", _开始.get_theme_font("font"))
	钮.add_theme_font_size_override("font_size", 24)
	for 名 in ["font_color", "font_hover_color", "font_pressed_color", "font_outline_color"]:
		钮.add_theme_color_override(名, _开始.get_theme_color(名))
	钮.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	钮.add_theme_constant_override("outline_size", 4)
	钮.add_theme_constant_override("shadow_offset_x", 0)
	钮.add_theme_constant_override("shadow_offset_y", 3)
	for 态 in ["normal", "hover", "pressed", "focus"]:
		钮.add_theme_stylebox_override(态, StyleBoxEmpty.new())


## 点一下开关：翻转状态、改文字、立刻生效、顺手存档。
func _切换(名: String) -> void:
	_开[名] = not _开[名]
	(_设置钮[名] as Button).text = _行文(名)
	_应用(名)
	_存设置()


## 把一个开关真正作用到引擎上：音效/音乐改总线静音，全屏/垂直同步改窗口。
func _应用(名: String) -> void:
	match 名:
		"音效", "音乐":
			AudioServer.set_bus_mute(_总线(名), not _开[名])
		"全屏":
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_FULLSCREEN if _开[名] else DisplayServer.WINDOW_MODE_WINDOWED)
		"垂直同步":
			DisplayServer.window_set_vsync_mode(
				DisplayServer.VSYNC_ENABLED if _开[名] else DisplayServer.VSYNC_DISABLED)


## 「音效」「音乐」两条总线不存在就建一条，都送到 Master；以后播放器把 bus 指过来就能分开调。
func _总线(名: String) -> int:
	var i := AudioServer.get_bus_index(名)
	if i >= 0:
		return i
	AudioServer.add_bus()
	i = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, 名)
	AudioServer.set_bus_send(i, "Master")
	return i


## 开机读存档并生效；没有存档就按默认（音效/音乐/垂直同步开，全屏关）。
func _读设置() -> void:
	var 配 := ConfigFile.new()
	if 配.load(设档) == OK:
		for 名 in 设置项:
			_开[名] = bool(配.get_value("设置", 名, _开[名]))
	for 名 in 设置项:
		_应用(名)


func _存设置() -> void:
	var 配 := ConfigFile.new()
	for 名 in 设置项:
		配.set_value("设置", 名, _开[名])
	配.save(设档)


func _按设置() -> void:
	if _开始中:
		return
	_翻面(true)


func _按返回() -> void:
	_翻面(false)


## 木板原地「翻面」：旧的一页横向压扁到 0，换上另一页再从 0 展开；
## 轴心在两页中心（_对齐轴心 设的 pivot_offset），所以是在板中间翻。
func _翻面(到设置: bool) -> void:
	if _翻面中:
		return
	_翻面中 = true
	_停摆 = false
	var 旧 := _菜单组 if _菜单组.visible else _设置组
	var 新 := _设置组 if 到设置 else _菜单组
	var 收 := create_tween()
	收.tween_property(旧, "scale:x", 0.0, 0.10).set_ease(Tween.EASE_IN)
	await 收.finished
	旧.visible = false
	旧.scale.x = 1.0
	新.scale.x = 0.0
	新.visible = true
	var 展 := create_tween()
	展.tween_property(新, "scale:x", 1.0, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await 展.finished
	_翻面中 = false


## 木板两个上角的洞位（悬吊局部坐标）。木板左上角在 (-106, 337)，
## 洞钻在离板边约 30、28 像素处，绳子下端就收进这两个洞。
const 左洞 := Vector2(-76, 365)
const 右洞 := Vector2(124, 365)


## 绳子 + 洞 + 结，一次摆好。整根绳：左洞→别下短尾→标题背后穿上来→
## 搭号顶→沿号右趴追→右洞。前段露在字前；背后连接段 z=-1
## 藏字后，前段 z=0、树序在标题后画字上。z 层：木板-3 → 洞-2 → 背绳-1 →
## 标题0 → 前绳0（树序在标题后）→ 结+1。两端收进洞里，结打在洞前。
func _做绳子() -> void:
	_木板.z_index = -3
	var 洞贴 := _洞贴图()
	var 结贴 := _结贴图()
	var 待插: Array[Node] = []
	待插.append(_洞精灵(左洞, 洞贴))
	待插.append(_洞精灵(右洞, 洞贴))
	for 侧 in 2:
		var 点 := _绳锚(侧)
		var 层 := 0
		var 绳 := _绳线(点, 4.6, Color(0.82, 0.66, 0.44, 1))
		绳.add_to_group("绳")
		绳.z_index = 层
		var 影 := _影子(绳)
		影.z_index = 层
		var 芯 := _绳线(点, 1.4, Color(0.97, 0.88, 0.68, 0.9))
		芯.z_index = 层
		待插.append_array([影, 绳, 芯])
	var 背点 := _背绳()
	var 背绳 := _绳线(背点, 4.6, Color(0.82, 0.66, 0.44, 1))
	背绳.z_index = -1
	var 背影 := _影子(背绳)
	背影.z_index = -1
	var 背芯 := _绳线(背点, 1.4, Color(0.97, 0.88, 0.68, 0.9))
	背芯.z_index = -1
	待插.append_array([背影, 背绳, 背芯])
	待插.append(_结精灵(左洞, 结贴))
	待插.append(_结精灵(右洞, 结贴))
	var 插入 := _木板.get_index() + 1
	for 节点 in 待插:
		_悬吊.add_child(节点)
		_悬吊.move_child(节点, 插入)
		插入 += 1


## 绳不从天上垂。左 = 「别」下一截短尾、微左倾收左洞；
## 右 = 上端搭「号」顶微拱，沿号右垂下、趴「追」右半字面，出「追」底后右弯收右洞。
## 这两段露在字前；背后连接见 _背绳()。
func _绳锚(侧: int) -> PackedVector2Array:
	if 侧 == 0:
		return _光滑([
			Vector2(-70, 278), Vector2(-78, 318), Vector2(-82, 340), 左洞])
	return _光滑([
		Vector2(-52, 36), Vector2(-16, 23), Vector2(19, 47),
		Vector2(35, 77), Vector2(46, 109), Vector2(54, 146),
		Vector2(57, 178), Vector2(54, 216), Vector2(51, 248),
		Vector2(49, 291), Vector2(60, 320), Vector2(90, 345), 右洞])


## 背后连接段（藏标题后、不露字前）：左短尾顶端往上，从「别」「号」
## 背后穿到右绳上端（搭号顶那点），整根绳连成一条。z=-1 藏标题后。
func _背绳() -> PackedVector2Array:
	return _光滑([
		Vector2(-70, 278), Vector2(-68, 250), Vector2(-60, 190),
		Vector2(-55, 120), Vector2(-58, 70), Vector2(-52, 36)])


## Catmull-Rom 光滑采样：曲线穿过每个锚点、转角处自动圆滑，布才软。
func _光滑(锚: Array, 每段数 := 12) -> PackedVector2Array:
	var 点 := PackedVector2Array()
	for i in 锚.size() - 1:
		var p0: Vector2 = 锚[maxi(i - 1, 0)]
		var p1: Vector2 = 锚[i]
		var p2: Vector2 = 锚[i + 1]
		var p3: Vector2 = 锚[mini(i + 2, 锚.size() - 1)]
		for j in 每段数:
			点.append(p1.cubic_interpolate(p2, p0, p3, float(j) / 每段数))
	点.append(锚[锚.size() - 1])
	return 点


func _绳线(点: PackedVector2Array, 宽: float, 色: Color) -> Line2D:
	var 绳 := Line2D.new()
	绳.points = 点
	绳.width = 宽
	绳.default_color = 色
	绳.joint_mode = Line2D.LINE_JOINT_ROUND
	绳.begin_cap_mode = Line2D.LINE_CAP_ROUND
	绳.end_cap_mode = Line2D.LINE_CAP_ROUND
	绳.antialiased = true
	return 绳


## 错位的暗影 —— 绳子才像贴在板前，而不是浮在板上。只造不挂，由 _做绳子 统一排顺序。
func _影子(绳: Line2D) -> Line2D:
	var 影 := Line2D.new()
	var 点 := PackedVector2Array()
	for p in 绳.points:
		点.append(p + Vector2(3, 4))
	影.points = 点
	影.width = 绳.width + 4.0
	影.default_color = Color(0, 0, 0, 0.35)
	影.joint_mode = Line2D.LINE_JOINT_ROUND
	影.begin_cap_mode = Line2D.LINE_CAP_ROUND
	影.end_cap_mode = Line2D.LINE_CAP_ROUND
	影.antialiased = true
	return 影


func _洞精灵(洞位: Vector2, 贴: ImageTexture) -> Sprite2D:
	var 洞 := Sprite2D.new()
	洞.texture = 贴
	洞.position = 洞位
	洞.z_index = -2
	return 洞


## 结打在洞前偏下一点：绳头收进洞里，结和两条短绳尾垂在板前。
func _结精灵(洞位: Vector2, 贴: ImageTexture) -> Sprite2D:
	var 结 := Sprite2D.new()
	结.texture = 贴
	结.position = 洞位 + Vector2(0, 4)
	结.z_index = 1
	return 结


## 钻出来的洞：外圈钻痕、里面黑、洞底内壁被光照亮一条边。
func _洞贴图() -> ImageTexture:
	var 图 := Image.create(24, 18, false, Image.FORMAT_RGBA8)
	for y in 18:
		for x in 24:
			var nx := (x - 11.5) / 11.0
			var ny := (y - 8.5) / 8.0
			if nx * nx + ny * ny > 1.0:
				continue
			var ix := (x - 11.5) / 8.0
			var iy := (y - 8.5) / 5.5
			var 色: Color
			if ix * ix + iy * iy <= 1.0:
				色 = Color(0.08, 0.05, 0.03) if y < 12 else Color(0.42, 0.30, 0.18)
			else:
				色 = Color(0.30, 0.20, 0.12) if y < 9 else Color(0.62, 0.47, 0.30, 0.8)
			图.set_pixel(x, y, 色)
	return ImageTexture.create_from_image(图)


## 绳结：一个鼓包 + 两道缠痕 + 两条垂下的短绳尾。
func _结贴图() -> ImageTexture:
	var 图 := Image.create(26, 30, false, Image.FORMAT_RGBA8)
	_画线段(图, Vector2(10, 12), Vector2(7, 27), 1.6, Color(0.60, 0.46, 0.28))
	_画线段(图, Vector2(16, 12), Vector2(20, 27), 1.6, Color(0.60, 0.46, 0.28))
	for y in 30:
		for x in 26:
			var nx := (x - 13.0) / 6.5
			var ny := (y - 9.0) / 5.5
			if nx * nx + ny * ny > 1.0:
				continue
			var 色 := Color(0.72, 0.56, 0.35)
			if y > 10:
				色 = Color(0.55, 0.42, 0.26)
			if y == 8 or y == 11:
				色 = Color(0.45, 0.33, 0.20)
			if (x - 10) * (x - 10) + (y - 6) * (y - 6) <= 4:
				色 = Color(0.95, 0.85, 0.62, 0.9)
			图.set_pixel(x, y, 色)
	return ImageTexture.create_from_image(图)


func _画线段(图: Image, a: Vector2, b: Vector2, 半宽: float, 色: Color) -> void:
	var 向 := b - a
	var 长2 := 向.length_squared()
	for y in 图.get_height():
		for x in 图.get_width():
			var t := clampf((Vector2(x, y) - a).dot(向) / 长2, 0.0, 1.0)
			if (Vector2(x, y) - (a + 向 * t)).length() <= 半宽:
				图.set_pixel(x, y, 色)


## 点「开始」：绳子被割断，吊着的木板带着菜单一起掉下去；
## 掉出屏幕后**直接**换到第一关 —— 不遮黑幕。
## 两张图的背景 / 地砖 / 主角站位本来就一模一样，所以玩家看不出换过场：
## 开始界面只是被「藏起来」了，而不是被一块黑布盖住再打开。
func _按开始() -> void:
	if _开始中:
		return
	_开始中 = true
	_停摆 = true
	if _入场补间 != null and _入场补间.is_valid():
		_入场补间.kill()
	# 世界不停：地砖继续滚、主角继续跑，只是板子从画面上掉下去。
	_割绳()
	await _掉落().finished
	# 掉到屏幕外了，整组吊绳 / 木板 / 菜单已经看不见 —— 现在直切，不会露馅。
	# 交相位就在这一瞬：读取屏幕左边那块砖此刻的位置，下一张图从同一处接着滚。
	# 两块砖始终差 1280，取小的那块 = 屏幕左边那一块的位置。
	# meta 的键只能用 ASCII（中文会报 Invalid metadata identifier），所以叫 tile_phase。
	get_tree().root.set_meta("tile_phase",
		minf(_地砖[0].position.x, _地砖[1].position.x))
	# 走「地图管理」登记过的关卡；路径只写在 数据/表/关卡表.tres 里，这里只认名字。
	MapManager.切到("第一关")


## 割绳那一下的白光：在绳子顶端（标题「号」上沿）划一道短亮线，随即收掉。
## 不新增贴图，纯运行时画，所以不占素材目录。
func _割绳() -> void:
	var 痕 := Line2D.new()
	痕.width = 3.0
	痕.default_color = Color(1, 0.97, 0.85, 1)
	痕.points = PackedVector2Array([Vector2(-104, 16), Vector2(-8, 46)])
	痕.joint_mode = Line2D.LINE_JOINT_ROUND
	痕.begin_cap_mode = Line2D.LINE_CAP_ROUND
	痕.end_cap_mode = Line2D.LINE_CAP_ROUND
	痕.z_index = 4
	_悬吊.add_child(痕)
	var 闪 := create_tween()
	闪.tween_property(痕, "width", 1.0, 0.2)
	闪.parallel().tween_property(痕, "modulate:a", 0.0, 0.2)
	闪.tween_callback(痕.queue_free)


## 整块吊组（绳 + 木板 + 菜单）往下坠：越掉越快，并顺着原倾角再歪一点。
## 返回这个补间，让 _按开始 可以等它掉完再换场（掉完时整组已经在屏幕外）。
func _掉落() -> Tween:
	var 落 := create_tween().set_parallel(true)
	落.tween_property(_悬吊, "position:y", _悬吊.position.y + 760.0, 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	落.tween_property(_悬吊, "rotation", _悬吊.rotation + 0.3, 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return 落


func _按退出() -> void:
	if _开始中:
		return
	get_tree().quit()


func _process(delta: float) -> void:
	# 地面一直往左走、主角站着不动 —— 看上去就是主角在往前跑。
	# 点了开始以后也不停：板子掉下去的 0.9 秒里世界照常跑，
	# 换场那一瞬间才把地砖相位交给下一张图（见 _按开始）。
	for 砖 in _地砖:
		砖.position.x -= 滚动速度 * delta
		if 砖.position.x <= -地砖宽 * 0.5:
			砖.position.x += 地砖宽 * 地砖数
	_摆动(delta)


## 吊着的一组（木板 + 绳子 + 菜单）绕吊点荡：目标角度是两条慢正弦叠出来的，
## 弹簧调得很软、追得慢 —— 整组总比目标慢半拍，看着像被绳子拽着甩。
## 鼠标停在选项上时定格不动（见 _光标进）。
func _摆动(delta: float) -> void:
	if _停摆:
		return
	_摆时 += delta
	var 目标 := 3.6 * sin(_摆时 * 0.72) + 1.1 * sin(_摆时 * 1.85 + 1.3)
	_摆速 += (目标 - _摆角) * 2.0 * delta
	_摆速 *= exp(-0.8 * delta)
	_摆角 += _摆速 * delta
	_悬吊.rotation = deg_to_rad(_摆角)


## 吊组从下方一点点升上来并淡入，像绳子把板子吊到位；标题是固定点，不参与。
func _入场() -> void:
	var 原位 := _悬吊.position
	_悬吊.position = 原位 + Vector2(0.0, 吊组入场上移)
	_悬吊.modulate.a = 0.0
	var 补间 := create_tween().set_parallel(true)
	_入场补间 = 补间
	补间.tween_property(_悬吊, "position", 原位, 吊组入场秒) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	补间.tween_property(_悬吊, "modulate:a", 1.0, 吊组入场秒 * 0.85) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
