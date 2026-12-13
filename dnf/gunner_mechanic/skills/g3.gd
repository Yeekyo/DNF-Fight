extends "res://dnf/gunner_mechanic/g_drone_skill.gd"
## 81 改装：G-3 猛禽
## 原版 passiveobject g3（move1 / round / beam / hit / broken，g3.atk）。每 prop(4)=0.5 秒对 prop(7)=700px 内最近的敌人
## 雷射一次魔法 prop(0)%；有 HP prop(1)（可被打掉，被打到 0 后 prop(6)=4 秒不能攻击）。
## 换型奖励：改装成 G-1 时 +prop(2)%、G-2 时 +prop(3)%，奖励持续 prop(5) 秒。持续 30 秒（估）。


func setup() -> void:
	drone_key = "g3"
	idle_motion = "po/animation/g3/move1"


func bonus_table() -> Dictionary:
	return {"g1": prop(2, 28), "g2": prop(3, 28)}


func on_launch(p: DnfPassiveObject) -> void:
	p.hp = prop(1, 3353)
	p.hp_max = p.hp
	p.hittable = true
	p.on_destroyed_cb = func(o: DnfPassiveObject) -> void:
		o.vars["stunned_until"] = owner.world.now_ms + prop(6, 4.0) * 1000.0


func tick(p: DnfPassiveObject, _dt: float) -> void:
	if owner.world.now_ms < float(p.vars.get("stunned_until", 0.0)):
		return
	if float(p.vars["acc"]) < prop(4, 0.5) * 1000.0:
		return
	var t = nearest(p, prop(7, 700))
	if t == null:
		return
	p.vars["acc"] = 0.0
	zap(t, prop(0, 13) * dmg_mul(p), 0.0, {"reaction": "none"})
	owner.world.play_fx("passiveobject/character/gunner/animation/g3/hit.ani", t.pos + Vector3(0, 0, 60), t.facing)
