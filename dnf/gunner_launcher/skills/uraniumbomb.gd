extends "res://dnf/gunner_launcher/launcher_skill.gd"
## 45 量子爆弹  指令：↑↓ + Z   决斗场 Lv15，CD 18s，MP 273
## 数值：prop(0)=lv(5) 爆炸范围 342px；prop(1)=lv(6) 导弹固定伤害 179；prop(2)=lv(0) 爆炸固定伤害 516；
##       prop(3)=lv(1)×0.1 感电几率 44.5%；prop(4)=lv(3)×0.001 感电 3 秒；prop(5)=lv(4) 感电伤害 10；prop(6)=lv(2) 感电 Lv68。
##       sd(0)=500：投放距离（估）。
## obj：uraniumbomb（导弹 missile 从高空落下，单帧循环带攻击框 atk uraniumbomb；落地切 middle_exp 爆炸 + floor / cloud 光效，
##      爆炸攻击 [etc attack info] UraniumBombExp.atk）。int data [-100, -1500, 100, 1500, 400, …] 估为导弹出现高度 1500、落速。
## 实现：施放动作（chr buff，估）后，在前方 sd(0) 内最近敌人处（没有则前方 300px）从高空落下导弹，
##       落地时爆炸（按范围放大判定，固定伤害），命中按几率感电（每秒 prop(5)）。
## 估：落下高度 / 速度、施放动作、范围换算基准。

const DROP_Z := 600.0      # 估（原版 1500，画面外）
const DROP_SPEED := 1500.0 # 估
const BASE_RANGE := 200.0  # 估


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func on_ani_end() -> void:
	var t = front_enemy(sd(0, 500.0))
	var at: Vector3 = Vector3(t.pos.x, t.pos.y, 0) if t != null else owner.pos + Vector3(300.0 * owner.facing, 0, 0)
	var m := spawn("po/uraniumbomb", Vector3.ZERO, {"pct": 0.0, "fixed": prop(1, 179.0), "vel": Vector3(0, 0, -DROP_SPEED),
		"life_ms": 3000.0, "max_hits": 1})
	m.pos = Vector3(at.x, at.y, DROP_Z)
	m.vel = Vector3(0, 0, -DROP_SPEED)
	var me = self
	m.on_update_cb = func(o, _dt):
		if not o.vars.get("exp", false) and o.pos.z <= 0.0:
			o.vars["exp"] = true
			me._explode(o)
	finish()


func _explode(o) -> void:
	o.pos.z = 0.0
	o.vel = Vector3.ZERO
	o.set_motion("po/animation/uraniumbomb/middle_exp", "po/attackinfo/uraniumbombexp")
	o.info.power(0.0, prop(2, 516.0) * heavy_mult())
	o.box = [-100, -30, 0, 200, 60, 150]   # 估：middle_exp 没有判定框，程序给一个爆炸范围
	o.scale_boxes(prop(0, 342.0) / BASE_RANGE, prop(0, 342.0) / BASE_RANGE, 1.0, false)
	o.life_ms = o.t_ms + 500.0
	o.hit_count.clear()
	o.world.play_fx("passiveobject/character/gunner/animation/uraniumbomb/floor_normal.ani", o.pos, o.facing, {"ground": true})
	o.world.play_fx("passiveobject/character/gunner/animation/uraniumbomb/cloud_normal.ani", o.pos, o.facing)
	# 原版 [etc motion] cloud / floor 各有 normal + dodge（叠加发光）两层，同时播（只补画面，判定仍用上面的程序框）
	o.world.play_fx("passiveobject/character/gunner/animation/uraniumbomb/floor_dodge.ani", o.pos, o.facing, {"ground": true})
	o.world.play_fx("passiveobject/character/gunner/animation/uraniumbomb/cloud_dodge.ani", o.pos, o.facing)
	var me = self
	o.on_hit_cb = func(_o, target, _d):
		me.try_status(target, me.prop(3, 44.5), "lightning", me.prop(4, 3.0) * 1000.0, {"dmg": me.prop(5, 10.0)})
