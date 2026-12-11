class_name LevelData
extends Resource
## 关卡数据 —— 一张图（或一关）一行。**表的用处只有两个：说清「这是什么」和「能不能进」。**
##
## 【属性名必须英文】Godot 读 .tres 只认 ASCII 属性名；中文属性名不报错、
## 静默落回默认值（2026-12-01 实测）。中文放分组标题、单位后缀和 label 的值上。

@export var id: StringName = &""
## 切场时用的名字。`MapManager.切到("第一关")` 认的就是这个，改它要同步改调用方。
@export var label: String = ""

## 【为什么存场景资源、不存路径字符串】《框架数据层模板》§2.7：
## 表里存 `"res://…tscn"` 这种路径 = 「指位置」，文件一挪目录就断，**而且是静默断**
## （表里看着好好的，跑起来才炸）；存 PackedScene 则由引擎按 UID 记住它，
## 改名 / 换目录都不会断。自检三问第一条就是「表里有没有一列写着 res://」。
@export var scene: PackedScene = null

## 0 = 正式（能进）｜1 = 废弃（做过、已作废，**切不进去**）｜2 = 副本（同一张图的旧备份）
## 默认 0：新加一条默认是「正式」。要废弃必须显式改成 1 —— 别让它悄悄继承成正式。
@export_enum("正式", "废弃", "副本") var state: int = 0

@export_group("废弃时才填")
## 被哪一关取代（填正式关的 id）。空 = 没有被取代，纯试验留下的。
@export var replaced_by: StringName = &""
## 为什么废弃 / 里面有什么。写清楚，半年后靠这一行认人。
@export_multiline var note: String = ""


func 是正式() -> bool:
	return state == 0


func 状态文字() -> String:
	match state:
		0: return "正式"
		1: return "废弃"
		2: return "副本"
	return "未知"
