extends "res://dnf/gunner_mechanic/robot_skill.gd"
## 27 RX-78 追击者
## 原版：monster 60002 rx78.mob（[attack kind] 115 × 16，攻击动作 boom）。放出后追向最近的敌人，贴身（50px，爆炸判定半径 65；.mob 写的 115 是索敌距离，估）即自爆；
## 持续 prop(1)=7 秒后也会自爆。爆炸 = 原版物件 po/rx78explosion（fireexplosion 动画 + rx78explosion.atk），魔法 prop(2)%。
## 同时存在上限 3 台（估，原版 exe 内）。


func setup() -> void:
	mob_key = "rx78"


func attacks() -> Array:
	# 出手不直接结算（hits = 0）：伤害由爆炸物件给
	return [{"id": "boom", "motion": "attack", "idx": 0, "atk": "", "kind": "ranged", "hits": 0, "range_x": 50, "range_y": 16,
		"cd_ms": 99999, "on_use": func(me: DnfSummon, _e, _t) -> void: _boom(me)}]


func on_spawned(s: DnfSummon) -> void:
	s.extra["explode"] = func() -> void: _boom(s)
	s.on_expire = func(me: DnfSummon, killed: bool) -> void:
		if not killed and not me.tags.has("boomed"):
			_boom(me, false)


func _boom(me: DnfSummon, expire := true) -> void:
	if me.tags.has("boomed"):
		return
	me.tags["boomed"] = true
	spawn_from(me, "po/rx78explosion", {"pct": prop(2, 428), "life_ms": 300.0}, 0.0)
	if expire:
		me.expire(false)
