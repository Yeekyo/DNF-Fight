extends "res://dnf/mage_summoner/summon_skill.gd"
## 21 精灵召唤：亚德炎（火精灵）  ↑↓→ + Z
## 原版：monster 60007 magefirespirit.mob（[static data] [0, 0, 60007, …]）。一次召唤 prop(2)=4 只，同一张地图上限 prop(3)=7，
## 存在 prop(1)=20 秒。攻击：attack1 + fire1attack1.atk 近身火属性魔法 prop(4)% + prop(5)，冷却 prop(4) 秒（level_property 顺序）。
## 射程取 .mob [attack kind] 第 1 组（80 × 20）。


func setup() -> void:
	mob_key = "magefirespirit"


func spawn_opts() -> Dictionary:
	per_cast = int(prop(2, 4))
	map_cap = int(prop(3, 7))
	return super.spawn_opts()


func attacks() -> Array:
	return [atk_entry("fire", "attack", 0, 0, prop(5, 77), prop(6, 19), prop(4, 1.67), mob_range(0, 80),
		{"magic": true, "element": "fire"})]
