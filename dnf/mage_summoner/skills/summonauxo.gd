extends "res://dnf/mage_summoner/summon_skill.gd"
## 45 契约召唤：魔界花袄索  →→ + Space
## 原版：monster 903 auxo.mob（植物，不移动：brain turret）。上限 prop(2)=2，存在 prop(1) 秒。
## 近身藤刺 attack1 + attack1.atk（200 × 50，冷却 prop(3)）物理 prop(6)% + prop(7)；
## 远端藤根 attack2（300 × 100，无攻击框 → 远程结算，冷却 prop(4)）物理 prop(8)% + prop(9)；
## 毒虫 attack3 + attack3.atk（350 × 50，冷却 prop(5)）魔法 prop(10)% + prop(11)，中毒每秒 prop(12)（持续估 5 秒）。混乱毒气未还原。


func setup() -> void:
	mob_key = "auxo"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 2))
	var o := super.spawn_opts()
	o["brain"] = "turret"
	return o


func attacks() -> Array:
	return [
		atk_entry("thorn", "attack", 0, 0, prop(6, 47), prop(7, 0), prop(3, 1.51), mob_range(0, 200)),
		atk_entry("root", "attack", 1, "", prop(8, 47), prop(9, 0), prop(4, 4.54), mob_range(1, 300), {"kind": "ranged"}),
		atk_entry("bug", "attack", 2, 2, prop(10, 38), prop(11, 0), prop(5, 30.26), mob_range(2, 350),
			{"magic": true, "status": {"kind": "poison", "pct": 100, "ms": 5000, "params": {"dmg": prop(12, 38)}}}),
	]
