extends "res://dnf/mage_summoner/summon_skill.gd"
## 77 精灵召唤：极光格雷林（高级光精灵）  ↑→← + Z
## 原版：monster 60022 magelighthigherspirit.mob。上限 prop(2)=1，存在 prop(1) 秒。
## 闪电：attack1（无攻击框 → 远程结算）光属性魔法 prop(4)%，冷却 prop(3) 秒，射程 300；
## 闪电 5 连发：attack2，prop(6)% × 5 段（间隔 150ms，估），冷却 prop(5) 秒；
## 死亡（被打死）时爆炸：周围 200 × 60（估）光属性魔法 prop(7)%。闪电盾反射（决斗场数值为 0）不做。


func setup() -> void:
	mob_key = "magelighthigherspirit"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("bolt", "attack", 0, "", prop(4, 66), 0.0, prop(3, 3.03), mob_range(0, 300), {"magic": true, "element": "light", "kind": "ranged"}),
		atk_entry("bolt5", "attack", 1, "", prop(6, 166) / 5.0, 0.0, prop(5, 5.04), mob_range(1, 300),
			{"magic": true, "element": "light", "kind": "ranged", "hits": 5, "hit_gap_ms": 150}),
	]


func on_spawned(s: DnfSummon) -> void:
	var pct := prop(7, 166)
	s.on_expire = func(me: DnfSummon, killed: bool) -> void:
		if killed:
			me.hit_area(200.0, 60.0, {"pct": pct, "magic": true, "element": "light"})
