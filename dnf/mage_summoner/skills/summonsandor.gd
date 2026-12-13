extends "res://dnf/mage_summoner/summon_skill.gd"
## 44 契约召唤：黑骑士桑德尔  ←→ + Space
## 原版：monster 901 sandorexpeller.mob。上限 prop(2)=1，存在 prop(1) 秒。
## 挥刀 attack（冷却 prop(3)）物理 prop(11)% + prop(12)；直刺 pierce（冷却 prop(4)）物理 prop(13)% + prop(14)，射程 120 / 300。
## 两个动作在本客户端没有攻击框（攻击框可能在原版另一图层），按出手帧对射程内目标结算（估）。
## 守护光环：每 prop(5) 秒为召唤者挂 10 秒（估）“sandor_guard”，期间召唤者受到的伤害减少 prop(6)%（本技能的受击前钩子）。
## 恢复自身 HP / Buff / 挑拨光环 / 防御光环未还原。


func setup() -> void:
	mob_key = "sandorexpeller"
	pre_hit_always = true


func on_owner_pre_hit(hit: Dictionary) -> void:
	if owner.status.has_buff("sandor_guard"):
		hit["dmg"] = int(float(hit["dmg"]) * (1.0 - prop(6, 25) / 100.0))


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("slash", "attack", 0, 0, prop(11, 70), prop(12, 0), prop(3, 1.05), mob_range(0, 120)),
		atk_entry("pierce", "attack", 1, 1, prop(13, 70), prop(14, 0), prop(4, 1.41), mob_range(1, 300), {"reaction": "down"}),
		atk_entry("guard", "etc", 0, "", 0, 0, prop(5, 35.17), Vector2.ZERO, {"kind": "self",
			"on_use": func(me: DnfSummon, _e, _t) -> void:
				if me.owner_char != null and is_instance_valid(me.owner_char):
					me.owner_char.status.add_buff("sandor_guard", 10000.0, {})}),
	]
