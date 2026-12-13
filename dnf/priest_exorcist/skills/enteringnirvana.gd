extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 38 破魔符  指令：→→ + Z   决斗场 Lv20，CD 2s，MP 90
## 数值：prop(0)=sd(3) 多段攻击 4 次；prop(1)=lv(0) 魔法攻击力 97%；prop(2)=lv(1)×0.1 减速几率 10.1%；
##       prop(3)=lv(3)×0.001 减速 4 秒；prop(4)=lv(4) 移速 −14%；prop(5)=lv(5) 攻速 −14%；prop(6)=lv(2) 减速 Lv59。
##       （HP / MP 恢复两项在决斗场为 0。）
## obj：po/enteringnirvana：符咒 talisman1 飞出（talisman2 为另一张符），碰到敌人或飞完射程时切换爆炸 exp1
##      （15 帧 1200ms，第 2~10 帧攻击框，atk enteringnirvana）。sd(2)=500 → 射程 500px（估），符速 FLY_SPEED。
## 估：飞行速度、射程、爆炸 4 段的判定间隔（按攻击帧时长 / 4）。

const FLY_SPEED := 700.0   # 估


func on_start() -> void:
	begin_throw()


func on_ani_end() -> void:
	if not throw_ani_end():
		finish()


func on_throw() -> void:
	var p := spawn("po/enteringnirvana", Vector3(50, 0, 70), {"pct": prop(1, 97.0), "vel": Vector3(FLY_SPEED, 0, 0),
		"life_ms": 4000.0, "pierce": true})
	p.vars["range_ms"] = sd(2, 500.0) / FLY_SPEED * 1000.0
	p.vars["exploded"] = false
	p.info.hitstop_ms = 0.0
	var me = self
	p.on_update_cb = func(o, _dt):
		if not o.vars["exploded"]:
			var hit := false
			for t in o.world.enemies_of(o.owner_char):
				if o.pos.distance_to(t.pos + Vector3(0, 0, 60)) < 55.0:
					hit = true
			if hit or o.t_ms >= float(o.vars["range_ms"]):
				me._explode(o)
	p.box = []   # 飞行中不造成伤害，碰到即爆炸


func _explode(o) -> void:
	o.vars["exploded"] = true
	o.vel = Vector3.ZERO
	o.set_motion("po/animation/enteringnirvana/exp1")
	o.life_ms = o.t_ms + o.ani.total_ms()
	o.max_hits = int(prop(0, 4.0))
	o.hit_interval_ms = 9.0 * 80.0 / maxf(1.0, prop(0, 4.0))   # 攻击帧约 9×80ms，平均分 4 段（估）
	o.on_hit_cb = func(_o, target, _dmg):
		try_status(target, prop(2, 10.1), "slow", prop(3, 4.0) * 1000.0, {"move": prop(4, 14.0), "attack": prop(5, 14.0)})
