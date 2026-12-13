extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 54 卫星光束  指令：↑↑↓↓ + Z   决斗场 Lv1，CD 140s，MP 881（觉醒）
## 数值：prop(0)=lv(0) 首次攻击物理攻击力 132%；prop(1)=sd(2)×0.001 追踪攻击间隔 0.3 秒；prop(2)=lv(1) 追踪攻击 28%；
##       prop(3)=lv(2)×0.001 持续 6 秒；lv(3)=5（估：追踪目标数 / 未用）。sd(0)=600：预警时长（估）。
## obj：passiveobject/character/gunner/satelasermanager.obj：预警 satelaserwarningfloor（500ms，贴地）→ 光束砸下
##      satelasercrashfloor（300ms，带攻击框，atk satelaser）→ 追踪 satelasermove（1000ms 循环，带攻击框）；
##      光束本体 satelaser / satelasercrash（光柱）作为点特效播放。
## 实现：施放动作（chr buff，光效 effect/satelaser/cast1~2）后在前方最近敌人（没有则前方 250px）处预警，
##       砸下打一次首次攻击，然后光束以 TRACK_SPEED 追踪最近的敌人，每 0.3 秒一段追踪攻击，6 秒后消失。
## 估：预警时长、追踪速度、追踪段的受击反应。

const TRACK_SPEED := 160.0   # 估


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.super_armor_ms = maxf(owner.super_armor_ms, 800.0)
	owner.play_motion("buff", 0, "cast")
	owner.fx_once({"ani": fx_path("satelaser/cast1")})
	owner.fx_once({"ani": fx_path("satelaser/cast2")})


func on_ani_end() -> void:
	var t = front_enemy(800.0)
	var at: Vector3 = Vector3(t.pos.x, t.pos.y, 0) if t != null else owner.pos + Vector3(250.0 * owner.facing, 0, 0)
	var warn := sd(0, 600.0)
	var m := spawn("po/satelasermanager", Vector3.ZERO, {"pct": prop(0, 132.0), "life_ms": warn + 300.0 + prop(3, 6.0) * 1000.0})
	m.pos = at
	m.box = []
	m.vars["stage"] = 0
	var me = self
	m.on_update_cb = func(o, dt):
		match int(o.vars["stage"]):
			0:
				if o.t_ms >= warn:
					o.vars["stage"] = 1
					o.set_motion("po/animation/satelasercrashfloor")
					o.world.play_fx("passiveobject/character/gunner/animation/satelasercrash.ani", o.pos, o.facing)
					o.world.play_fx("passiveobject/character/gunner/animation/satelaser.ani", o.pos, o.facing)
			1:
				if o.t_ms >= warn + 300.0:
					o.vars["stage"] = 2
					o.set_motion("po/animation/satelasermove")
					o.info.power(me.prop(2, 28.0) * me.heavy_mult())
					o.hit_interval_ms = me.prop(1, 0.3) * 1000.0
					o.info.hitstop_ms = 0.0
			2:
				if o.ani.finished:
					o.set_motion("po/animation/satelasermove")
					o.hit_interval_ms = me.prop(1, 0.3) * 1000.0
				var tgt = me._nearest(o.pos)
				if tgt != null:
					var d := Vector2(tgt.pos.x - o.pos.x, tgt.pos.y - o.pos.y)
					if d.length() > 4.0:
						var v: Vector2 = d.normalized() * TRACK_SPEED * float(dt) / 1000.0
						o.pos.x += v.x
						o.pos.y += v.y
	finish()


func _nearest(p: Vector3):
	var best = null
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		if best == null or p.distance_to(t.pos) < p.distance_to(best.pos):
			best = t
	return best
