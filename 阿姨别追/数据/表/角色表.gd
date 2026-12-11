class_name RoleTable
extends Resource
## 角色表 —— 装所有角色，按 id 取。全球只有这一个取数口（`单例/角色库.gd` 转发到这里）。
##
## 【坑，别踩】`items` 这个属性名**必须英文**。写成中文，.tres 里那一整行会被
## 静默忽略，表永远读出来是空的 —— 而且不报错，看起来像"表里明明有数据"。

@export var items: Array[RoleData] = []

var _索引 := {}
var _建过索引 := false

## 按 id 取一行。找不到会报错并返回 null（**不许用默认值兜底**：
## "看着正常、其实读的是默认数"比直接崩掉坏十倍）。
func 取(id: StringName) -> RoleData:
	if not _建过索引:
		for e in items:
			if e == null:
				continue
			if _索引.has(e.id):
				push_error("角色表：id 重复 —— " + str(e.id))
			_索引[e.id] = e
		_建过索引 = true
	var r = _索引.get(id)
	if r == null:
		push_error("角色表：没有这个 id —— " + str(id))
		return null
	_查必填(r)
	return r


## 必填项为 0 = 忘了在表里填（脚本默认值就是 0）。当场报错，不许静默跑 0。
## fall_speed / fall_gravity 不查：下落式关卡还没开工，那一组是留位。
func _查必填(r: RoleData) -> void:
	var 缺 := []
	if r.speed <= 0.0: 缺.append("speed（跑速）")
	if r.accel <= 0.0: 缺.append("accel（加速）")
	if r.friction <= 0.0: 缺.append("friction（摩擦）")
	if r.swing <= 0.0: 缺.append("swing（挥刀）")
	if r.recover <= 0.0: 缺.append("recover（收刀）")
	if not 缺.is_empty():
		push_error("角色表：「%s」这几项没填 —— %s" % [str(r.id), ", ".join(缺)])
