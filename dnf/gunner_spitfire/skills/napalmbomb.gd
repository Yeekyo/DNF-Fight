extends DnfSkill
## 53 地狱烈炎  指令：←↓→ + Z  决斗场 Lv15，CD 20s，MP 305.8，施放 600ms
## skl：“向前方地面投放可以爆炸的地狱烈炎弹，使周围敌人受到持续的火属性魔法伤害。”
## 数值（level row [588, 321, 435, 300, 150, 49, 4800]，static [1000, 500, 2000, 120, 120, 125]）：
##   prop(0)=lv1 爆炸范围 321px；prop(1)=lv0 爆炸魔法攻击力 588%；prop(2)=lv2 火焰地带范围 435px；prop(3)=lv6×0.001 火焰地带 4.8 秒；
##   prop(4)=sd0×0.001 多段间隔 1 秒；prop(5)=lv5 火焰地带魔法攻击力 49（固定）；prop(6)=lv3×0.1 移速 −30%；prop(7)=lv4×0.1 跳跃力 −15%；
##   prop(8)=sd1×0.001 蓄气时间上限 0.5 秒。
## obj：napalmbomb.obj（飞行 bullet.ani 循环；etc area1 / area2 为火焰地带两层静态图；NapalmBomb.atk 火属性魔法 [none]），
##      napalmbombexplosion.obj（explosiondodge.ani 前 5 帧攻击框 + explosion.ani 画面；NapalmBombExplosion.atk）。
## 实现：throw1 举起（施放时间）→ 按住 Z 蓄气最多 prop(8)（投掷距离 MIN_DIST~MAX_DIST 按蓄气插值，估）→ throw2 第 2 帧抛出，
##   落地：爆炸（prop(1)%，框按 prop(0) ÷ 174 放大）+ 火焰地带（宽 prop(2)，纵深 ×DEPTH，估）持续 prop(3)，
##   每 prop(4) 对范围内敌人造成固定 prop(5) 火属性魔法，并减速（移速 prop(6)、跳跃力 prop(7)，离开后 0.5 秒恢复）。

const MIN_DIST := 220.0   # 估
const MAX_DIST := 420.0   # 估
const THROW_VZ := 420.0   # 估
const EXP_BASE := 174.0   # explosiondodge 攻击框宽
const DEPTH := 0.3        # 估：火焰地带纵深 / 宽度


func on_start() -> void:
	play("throw1", "cast")
	owner.ani.paused = true
	vars["charge"] = 0.0


func on_update(dt: float) -> void:
	var cast := 600.0 if data.get("casting_time_ms") == null else float(data["casting_time_ms"])
	cast /= maxf(0.1, owner.rate("cast"))
	if phase == 0 and t_ms >= cast:
		var held: bool = owner.inp.is_held(DnfInput.Key.SKILL)
		if held and float(vars["charge"]) < prop(8, 0.5) * 1000.0:
			vars["charge"] = float(vars["charge"]) + dt
			return
		phase = 1
		play("throw2")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 2 and not vars.get("thrown", false):
		vars["thrown"] = true
		var k := clampf(float(vars["charge"]) / maxf(1.0, prop(8, 0.5) * 1000.0), 0.0, 1.0)
		var dist := lerpf(MIN_DIST, MAX_DIST, k)
		var t_fly := 2.0 * THROW_VZ / DnfConst.GRAVITY
		var b := spawn("napalmbomb", Vector3(25, 0, 80), {"vel": Vector3(dist / t_fly, 0, THROW_VZ), "gravity": 1.0,
			"life_ms": 4000.0, "on_update": _bomb_update})
		b.info = null


func on_ani_end() -> void:
	if phase == 1:
		finish()


func _bomb_update(o, _dt: float) -> void:
	if o.vars.get("landed", false) or o.pos.z > 0.0 or o.t_ms < 60.0:
		return
	o.vars["landed"] = true
	var at: Vector3 = Vector3(o.pos.x, o.pos.y, 0)
	o.kill()
	# 爆炸
	var e := spawn("napalmbombexplosion", Vector3.ZERO, {"pct": prop(1, 588.0)})
	e.pos = at
	var s := prop(0, 321.0) / EXP_BASE
	e.scale_boxes(s, s, 1.0)
	owner.world.play_fx("passiveobject/character/gunner/animation/napalmbomb/explosion.ani", at, owner.facing)
	# 火焰地带（两层静态图 + 程序判定框）
	var r := prop(2, 435.0)
	var life := prop(3, 4.8) * 1000.0
	var zone := spawn("napalmbomb", Vector3.ZERO, {"pct": 0.0, "fixed": prop(5, 49.0), "motion": "po/animation/napalmbomb/area1",
		"life_ms": life, "hit_interval_ms": prop(4, 1.0) * 1000.0,
		"box": [-r / 2.0, -r * DEPTH / 2.0, 0, r, r * DEPTH, 60]})
	zone.pos = at
	if zone.info != null:
		zone.info.power(0.0, prop(5, 49.0))
	var top := spawn("napalmbomb", Vector3.ZERO, {"motion": "po/animation/napalmbomb/area2", "life_ms": life})
	top.pos = at
	top.info = null
	var me = self
	zone.on_update_cb = func(z, _d): me._zone_slow(z, r)


func _zone_slow(z, r: float) -> void:
	for t in z.world.enemies_of(owner):
		if absf(t.pos.x - z.pos.x) <= r / 2.0 and absf(t.pos.y - z.pos.y) <= r * DEPTH / 2.0 and t.pos.z < 60.0:
			t.apply_status("slow", 500.0, {"move": prop(6, 30.0)}, owner)
			t.status.add_buff("debuff_napalm_jump", 500.0, {"jump_power_pct": -prop(7, 15.0)}, true)
