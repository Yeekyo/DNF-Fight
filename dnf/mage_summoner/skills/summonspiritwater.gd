extends "res://dnf/mage_summoner/summon_skill.gd"
## 22 精灵召唤：冰奈斯（水精灵）  ↓↑→ + Z
## 原版：monster 60006 magewaterspirit.mob。一次 prop(2)=1 只、地图上限 prop(3)、存在 prop(1) 秒。
## 近身：attack1 + water1attack1.atk 水属性魔法 prop(6)% + prop(7)，冷却 prop(4) 秒（100 × 30）；
## 远端：casting（无攻击框，出手帧直接结算）水属性魔法 prop(8)% + prop(9)，冷却 prop(5) 秒，射程 320 × 30（.mob 第 2 组）。
## 远端附带减速（估：原版水精灵远程为冰弹减速，几率 / 时长未在数据里，取 30% 2 秒）。


func setup() -> void:
	mob_key = "magewaterspirit"


func spawn_opts() -> Dictionary:
	per_cast = int(prop(2, 1))
	map_cap = int(prop(3, 7))
	return super.spawn_opts()


func attacks() -> Array:
	return [
		atk_entry("near", "attack", 0, 0, prop(6, 69), prop(7, 17), prop(4, 1.67), mob_range(0, 100), {"magic": true, "element": "water"}),
		atk_entry("far", "attack", 1, "", prop(8, 17), prop(9, 4), prop(5, 10.0), mob_range(1, 320),
			{"magic": true, "element": "water", "kind": "ranged", "status": {"kind": "slow", "pct": 30, "ms": 2000, "params": {"move": 30}}}),
	]
