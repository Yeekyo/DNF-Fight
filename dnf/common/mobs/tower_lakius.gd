extends DnfMobBehavior
## 鲁卡斯（55023，Boss）：受击时 GUARD_PCT% 几率举盾格挡（etc 1 Guard，1 秒内伤害 × 20%、不进硬直，估）；
## 第 4 招 SummonCage（召唤牢笼，射程 200）：远程命中束缚 2 秒（估）。

const GUARD_PCT := 20.0
var _guard := 0.0


func setup(s: DnfSummon) -> void:
	var e := s.attack_entry(4)
	if not e.is_empty():
		e["kind"] = "ranged"
		e["status"] = {"kind": "hold", "pct": 100.0, "ms": 2000.0}


func on_hit_taken(s: DnfSummon, attacker, _info, _dmg: int) -> void:
	if _guard <= 0.0 and s.act.is_empty() and s.pos.z <= 1.0 and s.world.roll(GUARD_PCT):
		_guard = 1000.0
		s.tags["dmg_taken_pct"] = 20.0
		s.super_armor_ms = 1000.0
		run_seq(s, [{"m": "etc", "i": 1}], attacker)


func step(s: DnfSummon, dt: float) -> void:
	super.step(s, dt)
	if _guard > 0.0:
		_guard -= dt
		if _guard <= 0.0:
			s.tags.erase("dmg_taken_pct")
