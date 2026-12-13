extends DnfSkill
## 44 死亡墓碑  指令：↑↓ + Z    决斗场 Lv6  CD 20s  MP 204
## 数值：prop(0) = lv(0)×2 施放范围 360px   prop(1) = lv(2) 每秒掉落数量 8 个   prop(2) = lv(1)×0.001 持续 3 秒
##       prop(3) = lv(3) 魔法攻击力 54（[level property] 类型 -2 = 固定伤害，每块墓碑）
##       prop(4) = lv(5)×0.1 诅咒几率 15.2%   prop(5) = lv(6)×0.001 诅咒持续 10 秒   prop(6) = lv(7) 减少四维 30   prop(7) = lv(4) 诅咒 Lv46
## obj：po/tombstonerain（生成器，无动画）→ 持续期间不断落下 po/tombstone（墓碑：tombstone.ani 第 1~5 帧攻击框，
##      [etc motion] tombstoneglow1/2 光、tombstonedust 落地尘；atk po/attackinfo/tombstone 暗属性魔法、击倒）
##      墓碑与攻击信息生成器漏掉，已写入 data_extra.txt。
## 行为：施放动作（summon1，估）后在自身周围半径 prop(0) 内随机落下墓碑，每秒 prop(1) 个，持续 prop(2) 秒；
##       每块墓碑对每个目标最多命中一次，命中按几率诅咒。生成器留在施放位置（估）。
## 未实现：诅咒的四维减少（内核没有四维属性，只有诅咒状态与画面）。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
const U := preload("res://dnf/swordman_soulbender/ghost_util.gd")

var _gen: DnfPassiveObject = null
var _acc := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("summon1", "cast")
	var me = self
	_acc = 0.0
	_gen = spawn("po/tombstonerain", Vector3.ZERO, {"life_ms": prop(2, 3.0) * 1000.0,
		"on_update": func(o, dt): me._rain(o, dt)})
	_gen.info = null


func _rain(o, dt: float) -> void:
	_acc += dt
	var interval := 1000.0 / maxf(1.0, prop(1, 8.0))
	while _acc >= interval:
		_acc -= interval
		_drop(o)


func _drop(o) -> void:
	var r := prop(0, 360.0)
	var a := rng().randf() * TAU
	var d := sqrt(rng().randf()) * r
	var at: Vector3 = o.pos + Vector3(cos(a) * d, sin(a) * d * 0.25, 0)   # 纵深按 0.25 压扁（估）
	if owner.world != null:   # 落点限制在场地内
		var sr: Rect2 = owner.world.stage_rect
		at.x = clampf(at.x, sr.position.x, sr.end.x)
		at.y = clampf(at.y, sr.position.y, sr.end.y)
	var me = self
	var stone := spawn("po/tombstone", Vector3((at.x - owner.pos.x) * owner.facing, at.y - owner.pos.y, 0), {
		"motion": "po/animation/tombstone", "atk": "po/attackinfo/tombstone", "pct": 0.0, "fixed": prop(3, 54.0),
		"max_hits": 1, "on_hit": func(_s, t, _d): me._curse(t)})
	stone.set_buff_fx("glow", {"loop": [{"ani": U.PO_FX + "tombstoneglow1.ani"}, {"ani": U.PO_FX + "tombstoneglow2.ani"}]})
	if owner.world != null:
		owner.world.play_fx(U.PO_FX + "tombstonedust.ani", at, owner.facing, {"ground": true})


func _curse(t) -> void:
	try_status(t, prop(4, 15.2), "curse", prop(5, 10.0) * 1000.0, {"level": prop(7, 46.0), "stat": prop(6, 30.0)})


func on_ani_end() -> void:
	finish()
