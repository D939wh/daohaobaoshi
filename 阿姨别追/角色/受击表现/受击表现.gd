extends Node
## 受击表现（通用）：钝帧 → 震屏 → 闪白 → 红粒子 → 音效。
##
## 【谁在用】
##   - 学生：`角色/学生/受击表现.gd` 只是继承本文件，一个数都不覆写；
##   - 跑道怪：`角色/跑道怪/跑道怪.tscn` 里挂本文件，在场景里把几项调轻（见那个 tscn）。
## **观感只有这一份** —— 想让两边一起变，改这里；某个角色想不一样，去它自己的场景里覆盖导出值。
##
## 这里**不负责击退 / 击飞** —— 往哪飞、飞多远是各自身体的事（学生的 `被击退()`、
## 怪的 `被打中()`）。本节点只管「看起来被打中了」这一层，删掉它游戏照样能跑，只是没反馈。
##
## 三个坑写在前面：
## 1. 钝帧用 `Engine.time_scale = 0`。《恢复用的计时器必须 ignore_time_scale=true》，
##    否则 time_scale=0 时计时器自己也被冻住，永远不响 —— 整局卡死。
## 2. 闪白必须用着色器。modulate 是乘法，白色乘不出白；只有混色能把彩色图「洗」成白。
## 3. 纯代码画的角色（跑道怪）没有 Sprite2D 可挂，这时把材质挂到它**自己**身上，
##    它 `_draw()` 出来的每一笔都跟着变白。子节点（红点粒子）不吃父材质，不会被洗白。

@export_group("钝帧")
## 挨打瞬间整局冻住多久（秒）。0 = 不钝帧（一排怪同时被打时别开，会卡）
@export var 钝帧时长: float = 0.06

@export_group("震屏")
## 屏幕抖多少（像素）。6~8 是「挨了一下」的量级，超过 12 就变成爆炸了
@export var 震动幅度: float = 7.0
@export var 震动时长: float = 0.22

@export_group("闪白")
## 白光淡掉用多久（秒）。钝帧期间会一直保持全白，放开后才开始淡
@export var 闪白时长: float = 0.13

@export_group("红粒子")
@export var 粒子数量: int = 16
@export var 粒子颜色: Color = Color(0.89, 0.23, 0.20)
## 从身体哪个高度喷出来（本地像素，-y 向上）。学生 -22 是腰；怪按自己受击中心给。
@export var 粒子高度: float = -22.0
## 喷口矩形的半宽 / 半高：越大喷得越散。
@export var 粒子范围 := Vector2(7.0, 16.0)

@export_group("音效")
@export var 音量: float = -3.0

const 音效路径 := "res://素材/音效/受击_闷响.wav"
const 闪白着色器 := "res://角色/学生/闪白.gdshader"
const 粒子贴图 := "res://素材/特效/红点.png"

var _闪材: ShaderMaterial
var _闪剩: float = 0.0
var _震剩: float = 0.0
var _震原 := Vector2.ZERO
var _机: Camera2D
var _粒子: CPUParticles2D
var _音: AudioStreamPlayer
var _在冻 := false


func _ready() -> void:
	_搭闪白()
	_搭粒子()
	_搭音效()


func _exit_tree() -> void:
	# 万一场景在钝帧途中被释放，别把整局时间锁在 0
	if _在冻:
		Engine.time_scale = 1.0
	if is_instance_valid(_机):
		_机.offset = _震原


## 挨了一下。被打中时调这一句，其余不用管
func 打一下() -> void:
	_冻一下()
	_开始闪()
	_喷粒子()
	_播音()
	_开始震()


func _process(delta: float) -> void:
	# 闪白：钝帧期间 delta 是 0，所以白光会一直顶在 1.0，放开后才往下掉
	# 注意别用 `float(get_shader_parameter(...))` 判断 —— 没设过的参数返回 null，
	# 对 null 调 float() 会每帧刷一条 SCRIPT ERROR。这里只看自己的 _闪剩。
	if _闪材 != null:
		if _闪剩 > 0.0:
			_闪剩 = maxf(_闪剩 - delta, 0.0)
			_设闪白(_闪剩 / maxf(闪白时长, 0.001))
			if _闪剩 <= 0.0:
				_设闪白(0.0)

	# 震屏：幅度按剩余时间平方衰减，尾巴自然收住
	if _震剩 > 0.0:
		_震剩 = maxf(_震剩 - delta, 0.0)
		if is_instance_valid(_机):
			var 衰 := _震剩 / maxf(震动时长, 0.001)
			var 幅 := 震动幅度 * 衰 * 衰
			_机.offset = _震原 + Vector2(randf_range(-幅, 幅), randf_range(-幅, 幅))
			if _震剩 <= 0.0:
				_机.offset = _震原


# —— 四件事各自一个小函数，将来要换成「按伤害大小分档」只改这里 ——

func _冻一下() -> void:
	if 钝帧时长 <= 0.0 or _在冻:
		return
	_在冻 = true
	Engine.time_scale = 0.0
	# 第三个参数 false = 不按物理帧，第四个 true = **忽略 time_scale**（关键）
	await get_tree().create_timer(钝帧时长, true, false, true).timeout
	Engine.time_scale = 1.0
	_在冻 = false


func _开始闪() -> void:
	if _闪材 == null or 闪白时长 <= 0.0:
		return
	_闪剩 = 闪白时长
	_设闪白(1.0)


func _设闪白(v: float) -> void:
	if _闪材 != null:
		_闪材.set_shader_parameter("flash", clampf(v, 0.0, 1.0))


func _开始震() -> void:
	# 幅度或时长给 0 = 这个角色不自己震屏（跑道怪的震屏由关卡统一做）
	if 震动幅度 <= 0.0 or 震动时长 <= 0.0:
		return
	var 机 := get_viewport().get_camera_2d()
	if 机 == null:
		return
	_机 = 机
	_震原 = 机.offset
	_震剩 = 震动时长


func _喷粒子() -> void:
	if _粒子 == null:
		return
	_粒子.restart()      # one_shot 模式下 restart 就是「重新喷一轮」


func _播音() -> void:
	if _音 == null:
		return
	_音.play()


# —— 搭节点：都在代码里建，免得场景文件里挂一堆看不懂的默认值 ——

func _搭闪白() -> void:
	if not ResourceLoader.exists(闪白着色器):
		push_warning("[受击] 找不到闪白着色器：%s" % 闪白着色器)
		return
	_闪材 = ShaderMaterial.new()
	_闪材.shader = load(闪白着色器)
	# 一个材质实例挂给全身所有 Sprite2D —— 同一个资源对象，改一次参数全身一起白
	var 主 := get_parent()
	var 挂了 := false
	if 主 != null:
		for n in 主.find_children("*", "Sprite2D", true, false):
			(n as Sprite2D).material = _闪材
			挂了 = true
		# 纯代码绘制的角色没有 Sprite2D：挂到自己身上，整笔 _draw 一起变白
		if not 挂了 and 主 is CanvasItem:
			(主 as CanvasItem).material = _闪材


func _搭粒子() -> void:
	_粒子 = CPUParticles2D.new()
	_粒子.name = "受击红点"
	if ResourceLoader.exists(粒子贴图):
		_粒子.texture = load(粒子贴图)
	_粒子.amount = 粒子数量
	_粒子.lifetime = 0.55
	_粒子.one_shot = true
	_粒子.explosiveness = 0.95        # 一口气全喷出来，不是慢慢漏
	_粒子.emitting = false
	_粒子.local_coords = false        # 飞出去之后不跟着人走
	_粒子.position = Vector2(0.0, 粒子高度)   # 身体中段
	_粒子.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_粒子.emission_rect_extents = 粒子范围
	_粒子.direction = Vector2(0.0, -1.0)
	_粒子.spread = 75.0
	_粒子.initial_velocity_min = 45.0
	_粒子.initial_velocity_max = 125.0
	_粒子.gravity = Vector2(0.0, 280.0)
	_粒子.color = 粒子颜色
	_粒子.z_index = 5                 # 盖在角色前面，看得见
	add_child(_粒子)


func _搭音效() -> void:
	if not ResourceLoader.exists(音效路径):
		push_warning("[受击] 找不到受击音效：%s" % 音效路径)
		return
	_音 = AudioStreamPlayer.new()
	_音.name = "受击音"
	_音.stream = load(音效路径)
	_音.volume_db = 音量
	add_child(_音)
