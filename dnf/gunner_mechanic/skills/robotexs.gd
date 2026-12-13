extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 29 Ex-S 毒蛇炮
## 原版：monster 60004 exs.mob（炮台，[attack kind] 射程 500 × 35）。持续 prop(1)=10 秒；每秒发射 prop(4)=5 发子弹
## （原版物件 po/exsviperbullet，魔法 prop(2)%），打完一轮休息 prop(5)=1.25 秒；时间到自爆 po/exsexplosion，魔法 prop(3)%。
## 子弹速度 700px/s（估）。

const BULLET_SPEED := 700.0


func setup() -> void:
	mob_key = "exs"


func spawn_opts() -> Dictionary:
	var o := super.spawn_opts()
	o["brain"] = "turret"
	var per_s := maxf(1.0, prop(4, 5))
	var rest := prop(5, 1.25) * 1000.0
	o["attacks"] = [{"id": "shot", "motion": "attack", "idx": 0, "atk": "", "kind": "ranged", "hits": 0, "range_x": 500, "range_y": 35,
		"cd_ms": 1000.0 / per_s, "on_use": func(me: DnfSummon, e: Dictionary, _t) -> void:
			spawn_from(me, "po/exsviperbullet", {"pct": prop(2, 64), "vel": Vector3(BULLET_SPEED, 0, 0), "life_ms": 800.0, "pierce": false}, 40.0)
			me.extra["shots"] = int(me.extra.get("shots", 0)) + 1
			if int(me.extra["shots"]) % int(per_s) == 0:
				me.cds["shot0"] = 1000.0 / per_s + rest}]
	return o


func on_spawned(s: DnfSummon) -> void:
	s.extra["explode"] = func() -> void: _boom(s)
	s.on_expire = func(me: DnfSummon, _killed: bool) -> void: _boom(me, false)


func _boom(me: DnfSummon, expire := true) -> void:
	if me.tags.has("boomed"):
		return
	me.tags["boomed"] = true
	spawn_from(me, "po/exsexplosion", {"pct": prop(3, 92), "life_ms": 300.0})
	if expire:
		me.expire(false)
