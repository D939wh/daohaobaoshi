class_name LevelTable
extends Resource
## 关卡表 —— 全工程「有哪些图、每张什么状态」的**唯一**登记处。
##
## 它取代了原来的 `数据/地图路由表.gd`（那份只有「名字 → 路径」两张图，没有状态，
## 所以废弃关卡和正式关卡看起来一模一样）。现在换成一张表：
##   · 正式 = 能进；
##   · 废弃 = 文件还在、但 `MapManager.切到()` 会**当场报错拒绝**（这是"物理关门"，
##     不是靠文档提醒"请不要用"）；
##   · 副本 = 同一张图的旧备份，留着只是没删。
##
## 【属性名必须英文】`items` 写成中文，整行会被 .tres 静默忽略，表永远是空的。

@export var items: Array[LevelData] = []

var _按id := {}
var _按名 := {}
var _建过 := false


func _建表() -> void:
	if _建过:
		return
	_建过 = true
	for e in items:
		if e == null:
			continue
		if _按id.has(e.id):
			push_error("关卡表：id 重复 —— " + str(e.id))
		_按id[e.id] = e
		if e.label != "":
			if _按名.has(e.label):
				push_error("关卡表：名字重复 —— " + e.label)
			_按名[e.label] = e


func 取(id: StringName) -> LevelData:
	_建表()
	var r = _按id.get(id)
	if r == null:
		push_error("关卡表：没有这个 id —— " + str(id))
	return r


## 按切场用的名字取（`MapManager.切到("第一关")` 走这里）。
func 按名字(名: String) -> LevelData:
	_建表()
	return _按名.get(名)


## 按场景路径取（`MapManager.切到路径()` 用它判断这张图是不是废弃的）。
## **比的是资源自己的路径，不是表里存的字符串** —— 表里不存路径（见《框架数据层模板》§2.7）。
func 按路径(路径: String) -> LevelData:
	_建表()
	for e in items:
		if e != null and e.scene != null and e.scene.resource_path == 路径:
			return e
	return null


## 场景资源（表里没绑就报错，不许静默返回 null 让上层去猜）。
func 取场景(id: StringName) -> PackedScene:
	var e := 取(id)
	if e == null:
		return null
	if e.scene == null:
		push_error("关卡表：「%s」这一行没绑场景资源" % e.label)
		return null
	return e.scene


## 所有正式关卡（能进的）。MapManager 启动只注册这些。
func 正式() -> Array:
	_建表()
	var 出 := []
	for e in items:
		if e != null and e.是正式():
			出.append(e)
	return 出


## 所有废弃 / 副本（进不去的）。给检查脚本和总览用。
func 已作废() -> Array:
	_建表()
	var 出 := []
	for e in items:
		if e != null and not e.是正式():
			出.append(e)
	return 出
