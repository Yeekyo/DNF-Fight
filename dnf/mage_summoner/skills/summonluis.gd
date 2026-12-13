extends "res://dnf/mage_summoner/summon_skill.gd"
## 46 契约召唤：露易丝大姐!  →↓→ + Space
## 原版：monster 902 luis.mob。上限 prop(2)=1，存在 prop(1) 秒。招式（冷却 prop(3..6) 秒，伤害 prop(7..11) 为固定值）：
## 杖攻击 attack + luis_attack.atk（120 × 50）固定 prop(7)；冰冻针刺 cast（300）魔法固定 prop(8)，冰冻（估 30% 1.5 秒）；
## 火球 cast（500）魔法固定 prop(9)；召唤寒冰柱 cast（500）魔法固定 prop(10)，冰冻（估 50% 2 秒）；
## 陨石（冷却未给出，估 = 火球冷却 × 2）魔法固定 prop(11)，击倒。施法动作无攻击框 → 出手帧对目标结算（原版为投射物，估）。


func setup() -> void:
	mob_key = "luis"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("staff", "attack", 0, 0, 0, prop(7, 95), prop(3, 1.51), mob_range(0, 120)),
		atk_entry("needle", "attack", 1, "", 0, prop(8, 71), prop(4, 6.05), mob_range(1, 300),
			{"kind": "ranged", "magic": true, "element": "water", "status": {"kind": "freeze", "pct": 30, "ms": 1500}}),
		atk_entry("fireball", "attack", 2, "", 0, prop(9, 427), prop(5, 7.57), mob_range(2, 500), {"kind": "ranged", "magic": true, "element": "fire"}),
		atk_entry("icepillar", "attack", 3, "", 0, prop(10, 228), prop(6, 7.57), mob_range(3, 500),
			{"kind": "ranged", "magic": true, "element": "water", "status": {"kind": "freeze", "pct": 50, "ms": 2000}}),
		atk_entry("meteor", "attack", 4, "", 0, prop(11, 356), prop(5, 7.57) * 2.0, mob_range(3, 500),
			{"kind": "ranged", "magic": true, "element": "fire", "reaction": "down"}),
	]
