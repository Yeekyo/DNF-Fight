extends DnfMobBehavior
## GBL 教神官（55008）：投掷（第 1、2 招 Throw，原版程序生成的投掷物，这里远程结算，射程 200）；
## HP 低于一半时狂暴一次：播 BerserkEffect，攻速 / 移速 +30%、攻击力 +30%（估）。修理（Repair）需要可修理的地图物件，没做。

var _berserk := false


func setup(s: DnfSummon) -> void:
	for i in [1, 2]:
		var e := s.attack_entry(i)
		if not e.is_empty():
			e["kind"] = "ranged"
			e["hit_frame"] = 2


func step(s: DnfSummon, dt: float) -> void:
	super.step(s, dt)
	if not _berserk and s.hp > 0.0 and s.hp < s.hp_max * 0.5:
		_berserk = true
		s.stat_bonus["atk_speed_pct"] = 30.0
		s.stat_bonus["move_pct"] = 30.0
		s.tags["atk_bonus_pct"] = 30.0
		for i in [5, 6]:
			var r := s.motion("etc", i)
			if r != "":
				s.world.play_fx(String(DnfData.ani(s.cid, r).get("src", "")), s.pos, s.facing)
