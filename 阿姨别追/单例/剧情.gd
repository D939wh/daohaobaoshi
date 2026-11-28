extends Node
## 剧情 —— 判定区把「路由名 + 谁踩进来的」报到这里，这里照 `数据/剧情表.gd` 演一遍。
##
## 【它只做三件事】查表 → 按「动作」分枝 → 把参数递给干活的模块。
## 它不许认识具体名词（阿姨、走廊、大门……那些只活在表里），
## 也不许自己算位置、自己 new 节点 —— 那是 `Summon` 的事。
##
## 【为什么中间要隔这一层】
##   判定区只认「路由名」，不认识戏；演出内容全在表里；真正动手的是各模块。
##   于是三件事可以分开改：加一块判定区（改清单）、换一出戏（改表）、
##   改摆位数学（改 Summon）—— 互不牵连。
##
## 【动作】现在有五种：
##   "召唤"   → `Summon.生成(场景, 参照=踩进来的人, 摆位)`，参数：场景/方位/留白/贴地/位置/名字/惊动
##   "切状态" → 把「白天/黑夜 + 和平/战争」递给**那个场景**的状态脚本（它自己换光照、自己广播）。
##              参数：时间 / 记忆 / 过渡（秒）/ 场景（可省 = 谁踩进来的那张图）
##   "播音效" → 放一段声音，放完自己删。参数：音效(res://) / 音量(dB) / 位置(Vector2，写了就是 2D 声)
##   "喊物件" → 按编号（或节点名）找到某件东西，喊它一个方法。
##              参数：编号 / 方法 / 参数(数组)。**鸭子类型**，和 `惊动` 同源 ——
##              表里只写名字，Story 不认识那件东西长什么样。
##   "记一笔" → 往剧情进度里记一个键。参数：键。
##              前置条件写在条目顶层 `"要求": ["键", ...]`，没满足就整条不演（`触发` 返回 false，
##              判定区会把「已触发」退回去，玩家下次走过来还能再演）。
##
## 【一条戏两种写法】都合法：
##   1) 单动作（老写法，保持不动）：`{ "动作": "召唤", ... }`
##   2) 多动作按序演（新）：        `{ "演": [ {...}, {...} ] }`
##
## 【挂载名】autoload 名是 `Story`（纯英文；中文挂载名会被引擎按 Latin-1 解成乱码）。

## 一出戏开演了。谁想跟着做点什么（播音效、记进度、弹字幕）就听这个，别去改判定区。
signal 剧情开始(名字: String, 谁: Node)
## 剧情进度多了一个键。字幕 / 存档 / 结算都能听，但谁也**不许**改别人的进度。
signal 进度(键: String)

const 表 := preload("res://数据/剧情表.gd")

## 这一局已经记下的剧情进度（键 → true）。跨场景活着，所以放在 autoload 里。
var 已有: Dictionary = {}


## 演一出戏。名字 = 剧情表里的键（判定区的「路由」写的就是它）。
## 返回 true = 真演了；false = 表里没这条 / 前置没满足 / 某个动作不认识（三种都会打印原因）。
func 触发(名字: String, 谁: Node = null) -> bool:
	var 条 = 表.剧情.get(名字, null)
	if 条 == null:
		push_error("[剧情] 没有这条戏：%s（表里有的：%s）" % [名字, 表.剧情.keys()])
		return false

	# 前置：少一个键就整条不演。判定区收到 false 会把「已触发」退回去，下次还能演。
	for 键 in 条.get("要求", []):
		if not 有进度(str(键)):
			print("[剧情] 「%s」还差前置「%s」，这次不演" % [名字, 键])
			return false

	# 两种写法：多动作按序演 / 单动作
	if 条.has("演"):
		for 一步 in 条["演"]:
			if not _做(名字, 一步, 谁):
				return false
	elif not _做(名字, 条, 谁):
		return false

	print("[剧情] 开演：%s" % 名字)
	剧情开始.emit(名字, 谁)
	return true


## 演一个动作。返回 false = 这个动作演砸了（配置错），整条戏停在这儿。
func _做(名字: String, 条: Dictionary, 谁: Node) -> bool:
	var 动作 := str(条.get("动作", ""))
	match 动作:
		"召唤":
			var 生 := Summon.生成(_场景(条), 谁, _摆位(条))
			# 表里写了 `"惊动": true` 的话，顺便告诉它「人在那儿」。
			# 走的是鸭子类型（只认方法名 `被惊动`），所以剧情表不认识任何具体角色 ——
			# 召唤一个箱子（没有这个方法）就自动什么都不发生。
			if 生 != null and bool(条.get("惊动", false)) and 生.has_method("被惊动"):
				生.被惊动(谁.global_position)
			return true
		"切状态":
			var 场景 := _状态宿主(谁, 条)
			if 场景 == null or not 场景.has_method("切换"):
				push_error("[剧情] 「%s」要切状态，但没找到带「切换()」的场景节点" % 名字)
				return false
			场景.切换(
				str(条.get("时间", "白天")),
				str(条.get("记忆", "和平")),
				float(条.get("过渡", 0.8))
			)
			return true
		"播音效":
			_播音效(条, 谁)
			return true
		"喊物件":
			return _喊物件(名字, 条)
		"记一笔":
			记进度(str(条.get("键", "")))
			return true
		_:
			push_error("[剧情] 「%s」的动作是「%s」，不认识（认识的：召唤 / 切状态 / 播音效 / 喊物件 / 记一笔）"
				% [名字, 动作])
			return false


## 表里的 `场景` 原样交给召唤模块去解析（它认 PackedScene 也认 res:// 路径）
func _场景(条: Dictionary):
	return 条.get("场景", "")


## 只把**摆位**相关的键挑出来递过去 —— 表里其它键（说明 / 动作 / 场景）
## 不是摆位参数，混进去会让摆位规则变得难查。`名字` 算摆位的一部分（生成时就用它命名）。
func _摆位(条: Dictionary) -> Dictionary:
	const 摆位键 := ["方位", "留白", "贴地", "位置", "名字"]
	var 结果 := {}
	for 键 in 摆位键:
		if 条.has(键):
			结果[键] = 条[键]
	return 结果


## 谁能接「切状态」：从踩进来的人往上找第一个有 `切换()` 的节点（就是那张图的根）。
## 不写死场景名 —— Story 不认识「校园」「宿舍楼」，只认「谁身上有这个方法」。
func _状态宿主(谁: Node, 条: Dictionary) -> Node:
	if 条.has("场景"):
		var 指定 = 条["场景"]
		if 指定 is Node and is_instance_valid(指定):
			return 指定
	var 现在: Node = 谁
	while 现在 != null:
		if 现在.has_method("切换"):
			return 现在
		现在 = 现在.get_parent()
	var 根 := get_tree().current_scene
	if 根 != null and 根.has_method("切换"):
		return 根
	return null


## 播一段声音。文件不存在只警告、不拦截后面的动作（demo 阶段音效常还没录）。
## 不传 `位置` = 全局声（UI 音、日记旁白）；传了 `位置` = 2D 声，越远越小。
func _播音效(条: Dictionary, 谁: Node) -> void:
	var 路 := str(条.get("音效", ""))
	if 路.strip_edges() == "":
		push_warning("[剧情] 有一条「播音效」没写音效路径，跳过")
		return
	if not ResourceLoader.exists(路):
		push_warning("[剧情] 音效文件不存在，跳过：%s" % 路)
		return
	var 流 := load(路)
	if 流 == null:
		push_warning("[剧情] 音效加载不了，跳过：%s" % 路)
		return
	var 根 := get_tree().current_scene
	if 根 == null:
		return
	var 播: Node
	if 条.has("位置"):
		播 = AudioStreamPlayer2D.new()
		根.add_child(播)
		播.global_position = 条["位置"]
	else:
		播 = AudioStreamPlayer.new()
		根.add_child(播)
	播.stream = 流
	播.volume_db = float(条.get("音量", 0.0))
	播.finished.connect(播.queue_free)
	播.play()
	if 谁 != null and not is_instance_valid(谁):
		return


## 按编号喊某件东西一个方法。**编号优先问总管**（清单建出来的物件都在账上）；
## 问不到就按名字在本场景里找 —— 这样地图里的装饰件（灯组、剪影）不用登记也能被喊。
func _喊物件(名字: String, 条: Dictionary) -> bool:
	var 编号 := str(条.get("编号", "")).strip_edges()
	if 编号 == "":
		push_error("[剧情] 「%s」的「喊物件」没写编号" % 名字)
		return false
	var 物: Node = Director.thing(编号)
	if 物 == null:
		var 根 := get_tree().current_scene
		if 根 != null:
			物 = 根.find_child(编号, true, false)
	if 物 == null:
		push_error("[剧情] 「%s」要喊「%s」，但总管账上、场景树里都没有它" % [名字, 编号])
		return false
	var 方法 := str(条.get("方法", "")).strip_edges()
	if not 物.has_method(方法):
		push_error("[剧情] 「%s」要喊「%s.%s()」，可它没有这个方法" % [名字, 编号, 方法])
		return false
	物.callv(方法, 条.get("参数", []))
	return true


# ============================================================
# 剧情进度（章节级，跨场景）
# ------------------------------------------------------------
# 和 `Match` 分家：Match 记「这一局谁逃了、哪扇门开了」，随重开清空；
# 剧情进度记「这一章走过哪几段」，重开一局**不该**丢 —— 所以住在 Story 里。
# ============================================================

func 有进度(键: String) -> bool:
	return 键.strip_edges() != "" and 已有.has(键.strip_edges())


func 记进度(键: String) -> void:
	var k := 键.strip_edges()
	if k == "":
		push_warning("[剧情] 记了一笔空键，跳过")
		return
	if 已有.has(k):
		return
	已有[k] = true
	print("[剧情] 记一笔：%s（现在共 %d 笔）" % [k, 已有.size()])
	进度.emit(k)


## 清掉一个进度键。重玩某一关时用：不让上次的通关记录把这关的出口直接打开。
func 清进度(键: String) -> void:
	var k := 键.strip_edges()
	if k == "":
		return
	已有.erase(k)
	print("[剧情] 清一笔：%s" % k)


## 重开一局时清空章节进度（现在没有地方调，留给以后「回主菜单」用）
func 清空进度() -> void:
	已有.clear()
