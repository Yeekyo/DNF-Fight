extends "res://dnf/mage_summoner/summon_skill.gd"
## 80 契约召唤：弗利特（小龙）  ↑↑ + Z
## 原版：monster 60030 babydragon.mob。上限 prop(2)=1，存在 prop(1) 秒。招式伤害为固定值：
## 撕咬 attackbite + attackbite.atk（60 × 30，冷却 prop(3)）物理固定 prop(6)；
## 火焰球 attackfireball（400，无攻击框 → 远程结算，冷却 prop(4)）火属性魔法固定 prop(7)；
## 火焰龙息 attackfirebreath（自带框 400 × 40，冷却 prop(5)）火属性魔法固定 prop(8)。


func setup() -> void:
	mob_key = "babydragon"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("bite", "attack", 0, 0, 0, prop(6, 136), prop(3, 0.9), mob_range(0, 60)),
		atk_entry("fireball", "attack", 2, "", 0, prop(7, 204), prop(4, 1.8), mob_range(2, 400), {"kind": "ranged", "magic": true, "element": "fire"}),
		atk_entry("breath", "attack", 3, "", 0, prop(8, 272), prop(5, 5.4), mob_range(3, 400), {"magic": true, "element": "fire"}),
	]
