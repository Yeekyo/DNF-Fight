extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 28 Ez-8 自爆者
## 原版：monster 60003 ez8.mob（没有攻击 / 移动动作，etc：stay2 闪烁、boom）。放置后原地待机，敌人靠近（100px，估）或
## 最多 prop(2)=6.6 秒后自爆：原版物件 po/ez8explosion，判定放大 prop(3)%，魔法 prop(4)%。
## 本体图在已裁剪的包 sprite_monster_gunner_ez8.NPK 里（缺图时只有影子与爆炸）。


func setup() -> void:
	mob_key = "ez8"


func spawn_opts() -> Dictionary:
	var o := super.spawn_opts()
	o["brain"] = "turret"
	o["life_ms"] = prop(2, 6.6) * 1000.0
	o["attacks"] = [{"id": "boom", "motion": "etc", "idx": 1, "atk": "", "kind": "ranged", "hits": 0, "range_x": 100, "range_y": 30,
		"cd_ms": 99999, "on_use": func(me: DnfSummon, _e, _t) -> void: _boom(me)}]
	return o


func on_spawned(s: DnfSummon) -> void:
	s.extra["explode"] = func() -> void: _boom(s)
	s.on_expire = func(me: DnfSummon, _killed: bool) -> void: _boom(me, false)


func _boom(me: DnfSummon, expire := true) -> void:
	if me.tags.has("boomed"):
		return
	me.tags["boomed"] = true
	var p := spawn_from(me, "po/ez8explosion", {"pct": prop(4, 842), "life_ms": 300.0})
	if p != null:
		owner.scale_object_boxes(p, prop(3, 152) / 100.0)
	if expire:
		me.expire(false)
