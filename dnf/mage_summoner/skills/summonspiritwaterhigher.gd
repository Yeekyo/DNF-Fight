extends "res://dnf/mage_summoner/summon_skill.gd"
## 78 精灵召唤：冰影阿奎利斯（高级水精灵）  ↑→→ + Z
## 原版：monster 60020 magewaterhigherspirit.mob。上限 prop(2)=1，存在 prop(1) 秒。
## 落冰：attack1（远程结算）水属性魔法 prop(4)%，冷却 prop(3) 秒，射程 300，冰冻几率（估 20%，1.5 秒）；
## 冰息：attack2（自带攻击框 150 × 30）prop(6)%，冷却 prop(5) 秒，减速（估 50% 2 秒）；
## 被打死时爆炸 200 × 60（估）prop(7)%。冰导弹（决斗场数值为 0）不做。


func setup() -> void:
	mob_key = "magewaterhigherspirit"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(2, 1))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("icefall", "attack", 0, "", prop(4, 66), 0.0, prop(3, 3.03), mob_range(0, 300),
			{"magic": true, "element": "water", "kind": "ranged", "status": {"kind": "freeze", "pct": 20, "ms": 1500}}),
		atk_entry("breath", "attack", 1, 1, prop(6, 166), 0.0, prop(5, 5.04), mob_range(1, 150),
			{"magic": true, "element": "water", "status": {"kind": "slow", "pct": 50, "ms": 2000, "params": {"move": 30}}}),
	]


func on_spawned(s: DnfSummon) -> void:
	var pct := prop(7, 166)
	s.on_expire = func(me: DnfSummon, killed: bool) -> void:
		if killed:
			me.hit_area(200.0, 60.0, {"pct": pct, "magic": true, "element": "water"})
