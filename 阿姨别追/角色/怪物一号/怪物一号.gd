extends CharacterBody2D
## 怪物一号（宿管·黑液）—— 第一关跑酷里从后面追上来的那一个。
##
## 皮用 `角色/宿管/黑液怪/黑液怪.gd`（纯代码画的黑色液体人形，2.4 米），
## 本脚本只负责「贴着地面朝玩家走」。不寻路、不攻击、不推门：
## 跑酷这一段只有一条直跑道，它只需要一直朝前追。
##
## 撞到玩家由第一关判定（被抓怎么重来是关卡规则，不是怪物规则）——
## 和「组件里不许出现游戏名词」是同一条：这里不认识「第几关」「重来」。
##
## 黑液皮原本挂在宿管身上，会读宿主这三个字段。这里给 0，
## 皮就当「没在挥击 / 没被定住」，只走巡逻/追击的本体动画。
var _挥阶段 := 0
var _挥计时 := 0.0
var _束缚剩余 := 0.0

## 追击速度（世界像素/秒）。由第一关在生成时按玩家走速的比例给。
@export var 速度: float = 768.0
## 追谁。第一关在 add_child 之前塞进来。
var 目标: Node2D = null

## 脚下的重力（第一关是 4 倍尺度，和学生同一条重力线）。
const 重力: float = 800.0

@onready var _皮: Node2D = $皮


func _ready() -> void:
	# 只认地形，不挡人：它从玩家身边擦过去也不会把人顶开。
	collision_layer = 0
	collision_mask = 1


func _physics_process(delta: float) -> void:
	if 目标 == null or not is_instance_valid(目标):
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	else:
		var 差 := 目标.position.x - position.x
		# 贴脸时别再左右抖：差很小就站住。
		velocity.x = 0.0 if absf(差) < 4.0 else signf(差) * 速度
	# 竖直：踩在地上就停，悬空就落。跑道是平的，不做跳。
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y += 重力 * delta
	move_and_slide()
	_皮.set("flip_h", velocity.x < 0.0)
