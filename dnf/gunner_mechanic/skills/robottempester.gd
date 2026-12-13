extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 63 空战机械：风暴
## 原版：monster 60018 tempester.mob（浮空 [floating height] 150，动作 bodygun1 / bodymissile）。
## 机枪：每次 1 发原版子弹 po/tempestergunbullet（魔法 prop(1)%），连发 5 发后停 1.2 秒（估），射程 400；
## 导弹：bodymissile，射程 550，冷却 4 秒（估），出手帧对目标结算魔法 prop(2)%（原版导弹为粒子 + 物件，未还原飞行）；
## 战斗 prop(3)=10 秒后自爆：原版物件 po/tempesterexplosion，魔法 prop(4)%。


func setup() -> void:
	mob_key = "tempester"


func spawn_opts() -> Dictionary:
	var o := super.spawn_opts()
	o["brain"] = "hover"
	o["life_ms"] = prop(3, 10.0) * 1000.0
	o["attacks"] = [
		{"id": "gun", "motion": "attack", "idx": 0, "atk": "", "kind": "ranged", "hits": 0, "range_x": 400, "range_y": 40, "cd_ms": 120.0,
			"on_use": func(me: DnfSummon, _e, _t) -> void:
				spawn_from(me, "po/tempestergunbullet", {"pct": prop(1, 53), "vel": Vector3(900, 0, -300), "life_ms": 700.0, "pierce": false})
				me.extra["shots"] = int(me.extra.get("shots", 0)) + 1
				if int(me.extra["shots"]) % 5 == 0:
					me.cds["gun0"] = 1200.0},
		{"id": "missile", "motion": "attack", "idx": 1, "atk": "", "kind": "ranged", "range_x": 550, "range_y": 60, "cd_ms": 4000.0,
			"pct": prop(2, 184), "magic": true, "reaction": "down"},
	]
	return o


func on_spawned(s: DnfSummon) -> void:
	s.extra["explode"] = func() -> void: _boom(s)
	s.on_expire = func(me: DnfSummon, _killed: bool) -> void: _boom(me, false)


func _boom(me: DnfSummon, expire := true) -> void:
	if me.tags.has("boomed"):
		return
	me.tags["boomed"] = true
	spawn_from(me, "po/tempesterexplosion", {"pct": prop(4, 211), "life_ms": 300.0}, -me.pos.z)
	if expire:
		me.expire(false)
