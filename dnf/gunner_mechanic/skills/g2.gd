extends "res://dnf/gunner_mechanic/g_drone_skill.gd"
## 80 改装：G-2 旋雷
## 原版 passiveobject g2（staynormal / staychargenormal / attacknormal / spark，g2body.atk）。
## 静电：每 prop(6)=1 秒对周围 150 × 50（估）的敌人魔法 prop(0)%；电波：充电冷却 prop(4)=2.5 秒，放电打 250 × 60（估）魔法 prop(1)%。
## 换型奖励：改装成 G-1 时 +prop(2)%、G-3 时 +prop(3)%。持续 30 秒（估，原版未给出）。


func setup() -> void:
	drone_key = "g2"
	idle_motion = "po/animation/g2/staynormal"


func bonus_table() -> Dictionary:
	return {"g1": prop(2, 40), "g3": prop(3, 40)}


func tick(p: DnfPassiveObject, dt: float) -> void:
	p.vars["wave"] = float(p.vars.get("wave", 0.0)) + dt
	if float(p.vars["acc"]) >= prop(6, 1.0) * 1000.0:
		p.vars["acc"] = 0.0
		for t in owner.world.enemies_of(owner):
			if is_instance_valid(t) and t.hp > 0.0 and absf(t.pos.x - owner.pos.x) <= 150.0 and absf(t.pos.y - owner.pos.y) <= 50.0:
				zap(t, prop(0, 9) * dmg_mul(p), 0.0, {"reaction": "none"})
	if float(p.vars["wave"]) >= prop(4, 2.5) * 1000.0:
		var hit := false
		for t in owner.world.enemies_of(owner):
			if is_instance_valid(t) and t.hp > 0.0 and absf(t.pos.x - owner.pos.x) <= 250.0 and absf(t.pos.y - owner.pos.y) <= 60.0:
				zap(t, prop(1, 41) * dmg_mul(p))
				hit = true
		if hit:
			p.vars["wave"] = 0.0
			owner.world.play_fx("passiveobject/character/gunner/animation/g2/spark.ani", owner.pos + Vector3(0, 0, 60), owner.facing)
