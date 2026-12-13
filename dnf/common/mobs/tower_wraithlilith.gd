extends DnfMobBehavior
## 魔女莉斯（50509，Boss）：
## - 第 1 招 TryBite → 抓住吸血（etc 0 DrainHP 循环，[int data] 2 = 2000ms），每下按伤害 50% 回自己 HP（估）→ etc 1 ReleaseBite；
## - 第 2 招 TryBite → 吸魔（etc 4 DrainMP），每下扣目标 MP（伤害的 50%，估）；
## - 第 3 招 AttackCallBat（召蝙蝠，射程 200~400）：远程 3 段（估）；第 4 招 AttackSajahu（咆哮）：近身命中几率眩晕（[int data] 5 = 10%）。
## [cooltime] 段未用。

func setup(s: DnfSummon) -> void:
	var unit := float(DnfSummon.monster_cfg()["hold_unit_ms"])
	var n := int(round(int_data(s, 2, 2000.0) / unit))
	var h: Array = s.modules.get("hold", []).duplicate()
	h.append({"attack_index": [1], "offset": [30, 0], "animation_index": [0], "min_hold": [n], "max_hold": [n],
		"unit": ["time"], "release_anim": [1], "tick_pct": [40.0], "final_pct": [60.0], "on_tick": [1], "drain": ["hp"]})
	h.append({"attack_index": [2], "offset": [30, 0], "animation_index": [4], "min_hold": [n], "max_hold": [n],
		"unit": ["time"], "release_anim": [1], "tick_pct": [25.0], "final_pct": [40.0], "on_tick": [1], "drain": ["mp"]})
	s.modules["hold"] = h
	enable(s, 3, {"kind": "ranged", "hits": 3, "hit_gap_ms": 250.0, "magic": true, "element": "dark", "pct": 45.0})
	var e := s.attack_entry(4)
	if not e.is_empty():
		e["status"] = {"kind": "stun", "pct": int_data(s, 5, 10.0), "ms": 1500.0}


func on_hold_tick(s: DnfSummon, t) -> void:
	var kind := String(s.act.get("m", {}).get("drain", ["hp"])[0])
	if kind == "hp":
		s.hp = minf(s.hp_max, s.hp + s.hp_max * 0.01)   # 估：每下回 1% 最大 HP
	elif t.mp_max > 0.0:
		t.mp = maxf(0.0, t.mp - t.mp_max * 0.05)        # 估：每下扣目标 5% MP
