extends DnfSkill
## 50 魔力印记  ←→→ + Z
## 原版：向前发射标靶弹 po/targetitball（射程 prop(0)px），命中的敌人被标记 prop(1) 秒：每 prop(2) 秒受魔法 prop(3)%，
## 范围 prop(4)px 内自己的召唤兽优先攻击它，且对它的攻击附加魔法攻击力 prop(5)%。
## 本实现：施法动作 throw_1（单手），出手时对前方射程内最近的敌人直接上标记（标靶弹的飞行省略，估）；
## 召唤兽 tags.focus_target = 目标、tags.atk_bonus_pct = prop(5)（对所有攻击生效，估）。

var _fired := false


func on_start() -> void:
	_fired = false
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_1-1", 0, "cast")


func on_ani_end() -> void:
	if not _fired:
		_fired = true
		_mark()
		owner.play_motion("throw_1-2", 0, "cast")
	else:
		finish()


func _mark() -> void:
	var best = null
	var bd := INF
	for t in owner.world.enemies_of(owner):
		if not is_instance_valid(t) or t.hp <= 0.0:
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if dx < -20.0 or dx > prop(0, 416) or absf(t.pos.y - owner.pos.y) > 80.0:
			continue
		if dx < bd:
			bd = dx
			best = t
	if best == null:
		return
	var tgt = best
	var dur := prop(1, 9) * 1000.0
	var gap := maxf(200.0, prop(2, 1) * 1000.0)
	var pct := prop(3, 12)
	owner.world.play_fx("character/mage/effect/animation/targetit.ani", tgt.pos + Vector3(0, 0, 100), tgt.facing)
	for s in owner.world.summons_of(owner):
		if absf(s.pos.x - tgt.pos.x) <= prop(4, 462):
			s.tags["focus_target"] = tgt
			s.tags["atk_bonus_pct"] = prop(5, 12)
	var o: DnfCharacter = owner
	var k := key
	var ticks := int(dur / gap)
	for i in ticks:
		owner.status.add_timer(gap * (i + 1), func() -> void:
			if is_instance_valid(tgt) and tgt.hp > 0.0 and is_instance_valid(o):
				var info := DnfAttackInfo.new()
				info.attack_type = "magic"
				info.source = k
				info.power_pct = pct
				info.reaction = "none"
				o.world.apply_hit(o, tgt, info), "targetit_%d" % i)
	owner.status.add_timer(dur, func() -> void:
		for s in o.world.summons_of(o):
			if s.tags.get("focus_target") == tgt:
				s.tags.erase("focus_target")
				s.tags.erase("atk_bonus_pct"), "targetit_end")
