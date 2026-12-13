extends "res://dnf/mage_summoner/summon_skill.gd"
## 23 精灵召唤：瑟冥特克（暗精灵）  ↑↓↓ + Z
## 原版：monster 60008 magedarkspirit.mob。一次 prop(2) 只、地图上限 prop(3)、存在 prop(1) 秒；
## attack1 + dark1attack1.atk 近身暗属性魔法 prop(5)% + prop(6)，冷却 prop(4) 秒。


func setup() -> void:
	mob_key = "magedarkspirit"


func spawn_opts() -> Dictionary:
	per_cast = int(prop(2, 4))
	map_cap = int(prop(3, 7))
	return super.spawn_opts()


func attacks() -> Array:
	return [atk_entry("dark", "attack", 0, 0, prop(5, 84), prop(6, 21), prop(4, 1.67), mob_range(0, 100),
		{"magic": true, "element": "dark"})]
