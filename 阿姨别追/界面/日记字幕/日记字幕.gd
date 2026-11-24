extends CanvasLayer
## 日记字幕 —— 每演完一出戏，屏幕下方浮一句旁白，两三秒后自己淡掉。
##
## 【它只读表，不改表】文案住在 `数据/剧情表.gd` 每条的 `字幕` 键里；
## 这里只负责「什么时候出、出多久」。想改台词只改表，不用碰这个脚本。
##
## 【为什么不做成对话框】有点头、有确认键的那种框会把玩家从「在记忆里」拽回「在看剧情」。
## 这里只有一行字，不拦操作、不暂停、不要求按键。

const 表 := preload("res://数据/剧情表.gd")

## 淡入 / 停留 / 淡出（秒）
const 淡入: float = 0.5
const 停留: float = 2.6
const 淡出: float = 0.8

@onready var 字: Label = get_node_or_null("字")

var _当前: Tween = null


func _ready() -> void:
	if 字 == null:
		push_error("[日记字幕] 没有名为「字」的 Label 子节点")
		return
	字.modulate.a = 0.0
	Story.剧情开始.connect(_演了)


func _演了(名字: String, _谁: Node) -> void:
	var 条: Dictionary = 表.剧情.get(名字, {})
	var 文本 := str(条.get("字幕", "")).strip_edges()
	if 文本 == "":
		return
	if _当前 != null and _当前.is_valid():
		_当前.kill()          # 上一句还没淡完就来了新的：直接掐掉，不要两句叠在一起
	字.text = 文本
	_当前 = create_tween()
	_当前.tween_property(字, "modulate:a", 1.0, 淡入)
	_当前.tween_interval(停留)
	_当前.tween_property(字, "modulate:a", 0.0, 淡出)
