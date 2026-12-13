extends DnfMobBehavior
## 族脚本 · 班图抓投（班图战士 55009、班图精锐卫士 50503）：
## 第 1 招 Choking：抓住掐脖子，[int data] 1 毫秒内掐 [int data] 0 下（hold 模块 time 单位），放开时击倒；
## 第 2 招 ThrowDown：动作自带攻击框（击倒），按普通近战处理。Choking 原版权重为 0 的（班图战士）给 20（估）。

const CHOKE_IDX := 1


func setup(s: DnfSummon) -> void:
	var dur := int_data(s, 1, 2000.0)
	var unit := float(DnfSummon.monster_cfg()["hold_unit_ms"])
	var n := int(round(dur / unit))
	var h: Array = s.modules.get("hold", []).duplicate()
	h.append({"attack_index": [CHOKE_IDX], "offset": [36, 0], "animation_index": [99], "min_hold": [n], "max_hold": [n],
		"unit": ["time"], "tick_pct": [100.0 / maxf(1.0, int_data(s, 0, 5.0))], "final_pct": [60.0]})
	s.modules["hold"] = h
	enable(s, CHOKE_IDX)
