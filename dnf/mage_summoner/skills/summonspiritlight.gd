extends "res://dnf/mage_summoner/summon_skill.gd"
## 24 精灵召唤：雷沃斯（光精灵）  ↑↓↑ + Z
## 原版：monster 60009 magelightspirit.mob。一次 prop(2) 只、地图上限 prop(3)、存在 prop(1) 秒；
## attack1 + light1attack1.atk 近身光属性魔法 prop(5)% + prop(6)，冷却 prop(4) 秒，射程 120 × 20。


func setup() -> void:
	mob_key = "magelightspirit"


func spawn_opts() -> Dictionary:
	per_cast = int(prop(2, 4))
	map_cap = int(prop(3, 7))
	return super.spawn_opts()


func attacks() -> Array:
	return [atk_entry("light", "attack", 0, 0, prop(5, 46), prop(6, 11), prop(4, 1.67), mob_range(0, 120),
		{"magic": true, "element": "light"})]
