extends Node
## 对局账本 —— 记三件事：哪扇门被真正解锁、谁已经跑出去了、谁阵亡了。
##
## 【它是什么】一块公开的事实板：不做判定、不管界面。
##   门解锁 / 有人逃出 / 有学生被打死，都往这里记一笔；别人想听就接这三条信号。
##   「对局结束」也只是记一面旗——宣布它的是结算界面（`界面/结算/`），账本不替谁做决定。
##
## 【为什么挂载名必须英文】autoload 用中文名会被引擎按 Latin-1 解成乱码，找不到。

## 某扇门被三块钥匙板真正解锁（不是被 E 推开）。
signal door_unlocked(门号: String)

## 有人逃出去了。`谁` = 那个人本身。同一个人只会发一次。
signal door_escaped(谁: Node)

## 有学生阵亡了。`谁` = 那个人本身。同一个人只会发一次。
## 什么时候发：两格血被打空、**且楼里只剩他一个人**那一刻（`student.gd` 的 `_检查判负()`）。
## 【2026-11-15 改口径】瘫了不再当场判死：楼里还有队友就只是趴着等人拉，
## 只有「最后一个人倒下」才算这局输了。
signal student_died(谁: Node)

## 已经解锁的门编号。被推开的门不进这里。
var door_open: Array[String] = []

## 已经逃出去的人。按人去重，顺序就是逃出的先后。
var escaped: Array[Node] = []

## 已经阵亡的学生。按人去重，顺序就是倒下的先后。
var died: Array[Node] = []

## 这一局是不是已经结束（失败结算宣布过了）。
## 只有结算界面有权置位；瘫着的还能不能蹭爬 / 自救看这面旗（`瘫痪.gd`）——
## 没挂结算的场景里打瘫人只记账、不算终局，自测靠这条活着。
var 对局结束: bool = false


## 这扇门是不是被解锁过
func is_door_unlocked(门号: String) -> bool:
	return 门号 in door_open


## 记一扇门被解锁。记过的门不再重复记、也不重复发信号
func register_unlock(门号: String) -> void:
	if 门号 in door_open:
		return
	door_open.append(门号)
	door_unlocked.emit(门号)
	print("[对局] %s 被真正解锁" % 门号)


## 记一个人逃出去。返回 true = 这是第一次记他（出口据此决定要不要弹提示）
func register_escape(谁: Node) -> bool:
	if 谁 == null or 谁 in escaped:
		return false
	escaped.append(谁)
	door_escaped.emit(谁)
	print("[对局] %s 逃出去了（第 %d 个）" % [谁.name, escaped.size()])
	return true


## 这个人是不是已经阵亡
func is_dead(谁: Node) -> bool:
	return 谁 in died


## 【2026-11-15 加】楼里还剩几个学生（「在场」的口径）。
##   · 逃出大门的不算 —— 人已经出去了，不该再帮楼里的人撑场子；
##   · 已经阵亡的不算 —— 账已经结了；
##   · **瘫着、被扛着、被扔在空中的都算** —— 他还在这栋楼里，还等着被拉起来。
## 谁需要它：学生判负（`student.gd` 的 `_检查判负`）——
## 瘫了只有在「楼里只剩他一个」时才算输，两人以上一律不判负。
## 只认 `"student"` 组：宿管、箱子、道具都不在组里，不会混进来。
func 在场学生() -> Array:
	var 名单: Array = []
	for 谁 in get_tree().get_nodes_in_group("student"):
		if 谁 in died:
			continue
		if 谁 in escaped:
			continue
		名单.append(谁)
	return 名单


## 记一个学生阵亡（两格血打空、且楼里只剩他一个人时，`student.gd` 的 `_检查判负()` 调）。
## 返回 true = 这是第一次记他（同一个人只广播一次）。
func register_death(谁: Node) -> bool:
	if 谁 == null or 谁 in died:
		return false
	died.append(谁)
	student_died.emit(谁)
	print("[对局] %s 阵亡了" % 谁.name)
	return true


## 宣布对局结束。只有结算界面调用；重复调无害。
func 结束对局() -> void:
	if 对局结束:
		return
	对局结束 = true
	print("[对局] 对局结束")


## 重开一局：把账本清空。结算按 Enter 重开时调用——
## autoload 不跟着场景重载，不清账的话新的一局背着上一局的死人和终局旗。
func reset_match() -> void:
	door_open.clear()
	escaped.clear()
	died.clear()
	对局结束 = false
