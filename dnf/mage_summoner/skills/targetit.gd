extends DnfSkill
## 50 魔力印记  ←→→ + Z
## 原版：向前发射标靶弹 po/targetitball（射程 prop(0)px），命中的敌人被标记 prop(1) 秒：每 prop(2) 秒受魔法 prop(3)%，
## 范围 prop(4)px 内自己的召唤兽优先攻击它，且对它的攻击附加魔法攻击力 prop(5)%。
## 本实现：施法动作 throw_1（单手），出手时选定前方射程内最近的敌人，发射标靶胶囊 po/targetitball（只显示）飞向它，
## 飞到目标处时在命中点播放 targetitballpaint1/2（颜料烟雾）并上标记（头顶 heyyou）；没有目标时胶囊飞满射程后消失。
## 召唤兽 tags.focus_target = 目标、tags.atk_bonus_pct = prop(5)（对所有攻击生效，估）。
## 估：胶囊速度 BALL_SPEED、出手点 BALL_AT、到达判定距离 REACH（原版 targetitball.ani 无攻击框，按到达目标处理）。

const BALL_SPEED := 800.0           # 估：px/s
const BALL_AT := Vector3(30, 0, 70) # 估：出手点（前移, 纵深, 高度）
const REACH := 20.0                 # 估
const PO_ANI := "passiveobject/character/mage/animation/"

var _fired := false


func on_start() -> void:
	_fired = false
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_1-1", 0, "cast")


func on_ani_end() -> void:
	if not _fired:
		_fired = true
		_fire()
		owner.play_motion("throw_1-2", 0, "cast")
	else:
		finish()


func _fire() -> void:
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
	var tgt = best
	var me = self
	var start: Vector3 = owner.pos
	var rng_px := prop(0, 416)
	# 有目标时多留一倍时间给追踪（目标移动），超出射程 +60 仍未追上就在原地结算（估）
	var life := rng_px / BALL_SPEED * 1000.0 * (2.0 if tgt != null else 1.0)
	var ball := spawn("po/targetitball", BALL_AT, {"life_ms": life,
		"vel": Vector3(BALL_SPEED, 0, 0),
		"on_update": func(o, _dt):
			if not is_instance_valid(tgt) or tgt.hp <= 0.0:
				return
			# 追向目标（受击框中部）：到达后上标记并消失
			var aim: Vector3 = tgt.pos + Vector3(0, 0, BALL_AT.z)
			var d: Vector3 = aim - o.pos
			if d.length() <= REACH or absf(o.pos.x - start.x) >= rng_px + 60.0:
				me._arrive(o, tgt)
				return
			o.vel = d.normalized() * BALL_SPEED})
	ball.info = null


func _arrive(o, tgt) -> void:
	if o.dead:
		return
	o.kill()
	if owner.world != null:
		owner.world.play_fx(PO_ANI + "targetitballpaint1.ani", o.pos, o.facing)
		owner.world.play_fx(PO_ANI + "targetitballpaint2.ani", o.pos, o.facing)
	_mark(tgt)


func _mark(tgt) -> void:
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
