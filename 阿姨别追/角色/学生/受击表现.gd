extends Node
## 受击表现：钝帧 → 震屏 → 闪白 → 红粒子 → 音效。
##
## 这里**不负责击退** —— 往哪飞、飞多远是 `student.gd` 的 `被击退()`（身体归冲量管）。
## 本节点只管「看起来被打中了」这一层，删掉它游戏照样能跑，只是挨打没反馈。
##
## 两个坑写在前面：
## 1. 钝帧用 `Engine.time_scale = 0`。《恢复用的计时器必须 ignore_time_scale=true》，
##    否则 time_scale=0 时计时器自己也被冻住，永远不响 —— 整局卡死。
## 2. 闪白必须用着色器。modulate 是乘法，白色乘不出白；只有混色能把彩色图「洗」成白。

@export_group("钝帧")
## 挨打瞬间整局冻住多久（秒）。0 = 不钝帧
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


## 挨了一下。`被打中()` 里调这一句，其余不用管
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
	if _闪材 == null:
		return
	_闪剩 = 闪白时长
	_设闪白(1.0)


func _设闪白(v: float) -> void:
	if _闪材 != null:
		_闪材.set_shader_parameter("flash", clampf(v, 0.0, 1.0))


func _开始震() -> void:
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
	for n in get_parent().find_children("*", "Sprite2D", true, false):
		(n as Sprite2D).material = _闪材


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
	_粒子.position = Vector2(0.0, -22.0)   # 身体中段
	_粒子.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_粒子.emission_rect_extents = Vector2(7.0, 16.0)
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
	_音.volume_db = -3.0
	add_child(_音)
