extends Node
## 地图管理 —— 全工程唯一的换场入口。
##
## 【名字】autoload 标识符必须英文（`MapManager`），因为 Godot 会把中文 autoload 名
## 按 Latin-1 解成乱码（工程里踩过这个坑，见 单例/关卡进度.gd 顶部备注）。
## 进树后把节点名改成「地图管理」，场景树里看到的就是主人要的那个名字。
## 代码里调 `MapManager.切到("第一关")`。
##
## 【抄的是哪套骨架】常驻 SceneRouter：
##   · 关卡先登记（`数据/表/关卡表.tres`），调用方只认名字；
##   · **只有标「正式」的关卡能进**：废弃关卡文件还在，但切过去会当场报错拒绝；
##   · 切场先取包、先实例化，装好了才动树 —— 取包或实例化失败就留在旧图；
##   · 同一帧里「挂新图 → 换 current_scene → 释放旧图」，中间没有空帧；
##   · 切场途中又来新请求：老请求令牌对不上，自己作废，不会出现半成品；
##   · 启动时把登记过的图全部预热，第一次切过去不用等。
##
## 【和参考实现不一样的地方】默认不盖遮罩。主人要的是「没有征兆」：
## 开始界面 → 第一关 两张图画面本来就接得上，盖黑布反而露出换场的痕迹。
## 旧场景需要淡出时传 `淡出秒 > 0`；遮罩由本节点统一持有、统一收掉，
## 不会像挂在 root 上那样永久留一层黑（2026-11-28 的 bug）。
##
## 【谁走这里】开始界面点开始、场景切换组件、关卡进度（重开 / 回选关）、结算重开。
## 新关卡必须先登记进关卡表，才会被注册；表里标「废弃」的一律进不去。

const 关卡表 := preload("res://数据/表/关卡表.tres")

## 名字 → 场景路径。`注册()` 往这里加。
var _路由: Dictionary = {}
## 已经登记过的路径；按路径直切时用来提醒「这张图还没登记」。
var _登记过的路径: Dictionary = {}
## 路径 → 已装好的 PackedScene。启动预热 + 第一次切时填。
var _包: Dictionary = {}
## 路径 → 正在异步读（避免同一个包重复发读请求）。
var _读中: Dictionary = {}

## 每次切场自增。协程醒来先对令牌，对不上就自我作废。
var _令牌: int = 0

## 淡出用的黑幕（只有老场景的 fade_time > 0 才用）。
var _遮罩层: CanvasLayer
var _遮罩布: ColorRect


func _ready() -> void:
	# 场景树里显示成主人要的名字；GDScript 全局名仍走 autoload 的英文键。
	name = "地图管理"
	_建遮罩()
	# 只注册「正式」关卡。废弃 / 副本留在表里当档案，不进路由 ——
	# 这就是"旧门物理关掉"：不是文档写「请勿使用」，是根本切不过去。
	# 表里存的是 PackedScene（引擎按 UID 记，挪目录不断）；这里取它的路径交给下面的加载流程。
	for 关 in 关卡表.正式():
		if 关.scene == null:
			push_error("[地图管理] 关卡表里「%s」标了正式，但没绑场景资源" % 关.label)
			continue
		注册(关.label, 关.scene.resource_path)
	# 预热：只把 PackedScene 读进内存，不实例化。开始界面 / 第一关都很轻，
	# 启动时读完，第一次切场就是瞬时的。
	for 路径 in _路由.values():
		if ResourceLoader.load_threaded_request(str(路径), "PackedScene") == OK:
			_读中[str(路径)] = true


## 登记一张图。以后新关卡在 `数据/表/关卡表.tres` 加一行、state 选「正式」就够了；
## 运行时要加也可以直接调这里。
func 注册(名字: String, 路径: String) -> void:
	if 名字 == "" or 路径 == "":
		push_error("[地图管理] 登记失败：名字或路径是空的")
		return
	_路由[名字] = 路径
	_登记过的路径[路径] = true


## 按名字切场。名字必须在 `数据/表/关卡表.tres` 里登记、且状态是「正式」。
## 淡出秒 = 0（默认）= 无缝直切；> 0 = 先盖黑再换。
func 切到(名字: String, 淡出秒: float = 0.0) -> void:
	var 关 := 关卡表.按名字(名字)
	if 关 == null:
		push_error("[地图管理] 关卡表里没有这张图：%s（先往 数据/表/关卡表.tres 加一行）" % 名字)
		return
	if not 关.是正式():
		push_error("[地图管理] 「%s」已标记为「%s」，不能再进。\n  原因：%s\n  要恢复：把关卡表里这一行的 state 改回「正式」。"
				% [名字, 关.状态文字(), 关.note])
		return
	if 关.scene == null:
		push_error("[地图管理] 「%s」这一行没绑场景资源（检查器里把对应的 .tscn 拖进去）" % 名字)
		return
	_切(关.scene.resource_path, 淡出秒)


## 按路径切场。给还没登记的老场景留的退路；新关卡不要用这个。
## 表里标「废弃 / 副本」的路径同样拒绝。
func 切到路径(路径: String, 淡出秒: float = 0.0) -> void:
	if 路径 == "":
		return
	var 关 := 关卡表.按路径(路径)
	if 关 != null and not 关.是正式():
		push_error("[地图管理] 按路径切到已「%s」的图被拒绝：%s" % [关.状态文字(), 路径])
		return
	if not _登记过的路径.has(路径):
		push_warning("[地图管理] 按路径直切一张没登记的图：%s（新关卡请先登记关卡表）" % 路径)
	_切(路径, 淡出秒)


## 当前这张图登记的名字（没登记返回 ""）。调试 / 选关页可以用。
func 当前名字() -> String:
	var 场景 := get_tree().current_scene
	if 场景 == null:
		return ""
	for 名 in _路由:
		if str(_路由[名]) == 场景.scene_file_path:
			return str(名)
	return ""


# ============================================================
# 内部
# ============================================================

func _切(路径: String, 淡出秒: float) -> void:
	_令牌 += 1
	var 我 := _令牌

	# 上一次可能是「盖黑盖到一半被取消」，这里先把它收掉；无缝切场不带着黑布走。
	if 淡出秒 <= 0.0 and _遮罩层.visible:
		await _揭黑(0.12)
	if 淡出秒 > 0.0:
		await _盖黑(淡出秒)
		if 我 != _令牌:
			return

	# 取包（启动预热过就是瞬时的；没预热才真的异步等）
	var 装 := await _取包(路径)
	if 我 != _令牌:
		return
	if 装 == null:
		push_error("[地图管理] 读不到场景：%s" % 路径)
		if 淡出秒 > 0.0:
			await _揭黑(0.15)
		return

	# 先实例化：这一步失败就还留在旧图，不会白屏。
	var 新图: Node = 装.instantiate()
	if 新图 == null:
		push_error("[地图管理] 实例化失败：%s" % 路径)
		if 淡出秒 > 0.0:
			await _揭黑(0.15)
		return

	# 同一帧里换树：先挂新的，再指 current_scene，最后释放旧的。
	var 根 := get_tree().root
	var 旧图 := get_tree().current_scene
	根.add_child(新图)
	get_tree().current_scene = 新图
	if 旧图 != null and 旧图 != 新图:
		旧图.queue_free()

	if 淡出秒 > 0.0:
		await _揭黑(maxf(淡出秒 * 0.8, 0.08))


## 取 PackedScene。优先用预热好的缓存；没有就走一次真正的异步读。
func _取包(路径: String) -> PackedScene:
	if _包.has(路径):
		return _包[路径]
	if not _读中.has(路径):
		if ResourceLoader.load_threaded_request(路径, "PackedScene") != OK:
			return _同步取包(路径)
		_读中[路径] = true
	while true:
		if _包.has(路径):
			_读中.erase(路径)
			return _包[路径]
		var 状 := ResourceLoader.load_threaded_get_status(路径)
		if 状 == ResourceLoader.THREAD_LOAD_LOADED:
			var 装 := ResourceLoader.load_threaded_get(路径) as PackedScene
			_读中.erase(路径)
			if 装 != null:
				_包[路径] = 装
			return 装
		if 状 == ResourceLoader.THREAD_LOAD_FAILED \
				or 状 == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_读中.erase(路径)
			return _同步取包(路径)
		await get_tree().process_frame
	return null


func _同步取包(路径: String) -> PackedScene:
	var 装 := load(路径) as PackedScene
	if 装 != null:
		_包[路径] = 装
	return 装


func _建遮罩() -> void:
	_遮罩层 = CanvasLayer.new()
	_遮罩层.name = "换场遮罩"
	_遮罩层.layer = 120
	_遮罩层.visible = false
	add_child(_遮罩层)

	_遮罩布 = ColorRect.new()
	_遮罩布.name = "黑"
	_遮罩布.color = Color(0, 0, 0, 0)
	_遮罩布.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_遮罩布.position = Vector2.ZERO
	_遮罩布.size = get_viewport().get_visible_rect().size
	_遮罩层.add_child(_遮罩布)


func _盖黑(秒: float) -> void:
	_遮罩层.visible = true
	_遮罩布.color.a = 0.0
	var 补 := create_tween()
	补.tween_property(_遮罩布, "color:a", 1.0, maxf(秒, 0.05))
	await 补.finished


func _揭黑(秒: float) -> void:
	var 补 := create_tween()
	补.tween_property(_遮罩布, "color:a", 0.0, maxf(秒, 0.05))
	await 补.finished
	_遮罩层.visible = false
