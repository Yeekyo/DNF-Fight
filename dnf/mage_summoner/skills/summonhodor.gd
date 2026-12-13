extends "res://dnf/mage_summoner/summon_skill.gd"
## 25 契约召唤：赫德尔（哥布林）  ↑ + Z
## 原版：monster 900 goblinhodor.mob。上限 prop(2)=1，存在 prop(1) 秒。招式（level_property 顺序，冷却 prop(3..9) 秒，
## 攻击力 %% + int 成对 prop(10..21)）：棒攻击 attack1（自带框）、重击 chargeattack（自带框）、投掷石头 throw、3 连投 triplethrow、
## 扩散投 fivethrow、投掷爆弹 throw（后三者无攻击框 → 远程结算，射程取 .mob [attack kind] 400 × 50）。Buff（冷却 prop(4)）不做。


func setup() -> void:
	mob_key = "goblinhodor"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("bat", "attack", 0, 0, prop(10, 43), prop(11, 0), prop(3, 1.32), mob_range(0, 80)),
		atk_entry("smash", "attack", 2, 0, prop(12, 43), prop(13, 0), prop(5, 2.64), mob_range(2, 80), {"reaction": "down"}),
		atk_entry("stone", "attack", 1, "", prop(14, 65), prop(15, 0), prop(6, 1.58), mob_range(1, 400), {"kind": "ranged"}),
		atk_entry("triple", "attack", 4, "", prop(16, 65), prop(17, 0), prop(7, 5.28), mob_range(4, 400), {"kind": "ranged", "hits": 3, "hit_gap_ms": 120}),
		atk_entry("spread", "attack", 5, "", prop(18, 39), prop(19, 0), prop(8, 9.23), mob_range(5, 400), {"kind": "ranged", "hits": 5, "hit_gap_ms": 80}),
		atk_entry("bomb", "attack", 6, "", prop(20, 39), prop(21, 0), prop(9, 26.38), mob_range(6, 400), {"kind": "ranged", "reaction": "down"}),
	]
