extends DnfSkill
## 30 召唤兽跟随  ↓→ + Space
## 原版：prop(0) 秒内召唤兽跟随召唤者（不主动出击），召唤兽物防 / 魔防 +prop(1)/prop(2)、HP +prop(3)%，
## 召唤者物防 / 魔防 +prop(4)/prop(5)、HP +prop(6)%；跟随结束后召唤兽获得“好战”buff prop(7) 秒：
## 移速 +prop(8)%、攻速 +prop(9)%、视野 +prop(11)px（加在索敌距离上）。
## 本实现：跟随期间召唤体大脑切到 "follow_only"（只跟随、不索敌）；防御直接加在 stats 上，到时间撤回（同鬼泣普戾蒙写法）。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_4-1", 0, "cast")
	var follow_ms := prop(0, 51.11) * 1000.0
	var brave_ms := prop(7, 21.33) * 1000.0
	_add_def(owner, prop(4, 960), prop(5, 960))
	var o: DnfCharacter = owner
	var pd := prop(4, 960)
	var md := prop(5, 960)
	owner.status.add_timer(follow_ms, func() -> void: _add_def(o, -pd, -md), "followme_owner")
	for s in owner.world.summons_of(owner):
		var me: DnfSummon = s
		var was: String = me.brain
		me.brain = "turret" if was == "turret" else "follow_only"
		_add_def(me, prop(1, 1280), prop(2, 1280))
		var extra := me.hp_max * prop(3, 24) / 100.0
		me.hp_max += extra
		me.hp += extra
		var sight_add := prop(11, 43.2)
		var mv := prop(8, 25.6)
		var asp := prop(9, 43)
		owner.status.add_timer(follow_ms, func() -> void:
			if not is_instance_valid(me) or me.removed:
				return
			me.brain = was
			me.sight += sight_add
			me.stat_bonus["move_pct"] = mv
			me.stat_bonus["atk_speed_pct"] = asp
			me.status.add_timer(brave_ms, func() -> void:
				me.stat_bonus.erase("move_pct")
				me.stat_bonus.erase("atk_speed_pct")
				me.sight -= sight_add, "brave"), "followme_%d" % me.get_instance_id())


static func _add_def(c, pd: float, md: float) -> void:
	if c == null or not is_instance_valid(c):
		return
	c.stats["physical defense"] = float(c.stats.get("physical defense", 0.0)) + pd
	c.stats["magical defense"] = float(c.stats.get("magical defense", 0.0)) + md


func on_ani_end() -> void:
	finish()
