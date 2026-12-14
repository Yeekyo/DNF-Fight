extends "res://dnf/gunner_mechanic/g_drone_skill.gd"
## 79 改装：G-1 柯洛纳
## 原版 passiveobject g1（staynormal / attack1）+ g1bullet（bullet / expair / expland，g1bullet.atk）。
## 持续 prop(1) 秒；每 prop(6)=0.6 秒对 500px（估）内最近的敌人发射一发 g1bullet，魔法 prop(0)%，敌人僵直 ×prop(2)%；
## 弹爆炸判定放大 prop(8)%。换型奖励：改装成 G-2 时 +prop(3)%、G-3 时 +prop(4)%。
## 子弹命中 / 到期 / 落到地面时消失，在原处按高度播 g1bullet 的 [etc motion] 爆炸画面：离地 ≤ LAND_Z 用 g1/expland，
## 否则 g1/expair（只补画面，伤害仍是子弹本身的一次命中；G1Exp.atk 的爆炸判定不另外结算）。LAND_Z 估。

const RANGE := 500.0
const BULLET_SPEED := 800.0
const LAND_Z := 20.0   # 估
const FX_EXP_AIR := "passiveobject/character/gunner/animation/g1/expair.ani"
const FX_EXP_LAND := "passiveobject/character/gunner/animation/g1/expland.ani"


func setup() -> void:
	drone_key = "g1"
	idle_motion = "po/animation/g1/staynormal"


func drone_life_ms() -> float:
	return prop(1, 33.57) * 1000.0


func bonus_table() -> Dictionary:
	return {"g2": prop(3, 93), "g3": prop(4, 93)}


func tick(p: DnfPassiveObject, _dt: float) -> void:
	if float(p.vars["acc"]) < prop(6, 0.6) * 1000.0:
		return
	var t = nearest(p, RANGE)
	if t == null:
		return
	p.vars["acc"] = 0.0
	var dir := 1 if t.pos.x >= p.pos.x else -1
	var dz: float = -(p.pos.z - 50.0) * BULLET_SPEED / maxf(60.0, absf(t.pos.x - p.pos.x))
	var off := Vector3((p.pos.x - owner.pos.x) * owner.facing, p.pos.y - owner.pos.y, p.pos.z)
	var b: DnfPassiveObject = owner.spawn_object("po/g1bullet", off, {"pct": prop(0, 52) * dmg_mul(p), "vel": Vector3(BULLET_SPEED, 0, dz),
		"life_ms": 900.0, "pierce": false})
	if b != null:
		b.facing = dir
		b.vel.x = BULLET_SPEED * dir
		owner.scale_object_boxes(b, prop(8, 110) / 100.0)
		if b.info != null:
			b.info.force_hit_stun_ms = DnfConst.HITSTUN_BASE_MS * prop(2, 220) / 100.0
		b.on_update_cb = func(o, _dt):
			if o.pos.z <= 0.0:   # 打到地面：落地爆炸
				o.pos.z = 0.0
				o.kill()
		b.on_end_cb = func(o):
			var land: bool = o.pos.z <= LAND_Z
			o.world.play_fx(FX_EXP_LAND if land else FX_EXP_AIR, Vector3(o.pos.x, o.pos.y, 0.0 if land else o.pos.z), o.facing)
