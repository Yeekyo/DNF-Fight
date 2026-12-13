extends DnfSkill
## 57 邪光波动阵  指令：↑↓↓ + Z    决斗场 Lv14  CD 20s
## 数值：prop(0) = lv(0) 捶击物理攻击力 87%   prop(1) = lv(1) 多段魔法攻击力 87%   prop(2) = lv(2) 邪光魔法攻击力 173%
##       prop(3) = lv(3) 扩散型魔法攻击力 34（固定伤害，15 级后的形态）   prop(4) = lv(4) 波动阵范围 420px   prop(5) = sd(2) 多段 5 次
## [static data] [60, 1500, 5, 5, 0]：sd(1) 波动阵持续 1500ms（估）、sd(2) 多段次数
## ani：animation/shockwaveareacast（2 帧 510ms）→ animation/shockwaveareasmash（4 帧 425ms，第 0 帧捶击攻击框）；
##      atk：attackinfo/shockwavearea（物理，推 100 浮空 100）
## obj：po/shockwavearea（basic shockwaveareahold1、etc shockwaveareahold2 / shockwaveareaexplosion；
##      atk po/attackinfo/shockwavearea 魔法击倒；etc attack info shockwaveareaexplosion 魔法击倒）
## 行为：蓄力后捶击地面（物理），在捶击点生成圆形波动阵：持续 sd(1) 内对阵内敌人多段魔法攻击 prop(5) 次，
##       结束时邪光爆炸（魔法 prop(2)）。原版效果 shockwavearea/cast、smash、area。
## 未做：15 级后的扩散型攻击（shockwavearea1 等 .act 驱动的物件）。
## 估：波动阵中心距离 CENTER_X、纵深半径 = 横向 × DEPTH_RATIO、判定高度 AREA_H。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const CENTER_X := 140.0
const DEPTH_RATIO := 0.4
const AREA_H := 140.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("shockwaveareacast", "cast")
	owner.fx_once({"ani": U.FX + "shockwavearea/cast.ani"})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("shockwaveareasmash")
		set_attack("attackinfo/shockwavearea", prop(0, 87.0))
		owner.fx_once({"ani": U.FX + "shockwavearea/smash.ani"})
		_area()
		return
	finish()


func _area() -> void:
	var r := prop(4, 420.0) * 0.5
	var ry := r * DEPTH_RATIO
	var n := maxi(1, int(prop(5, 5.0)))
	var life := sd(1, 1500.0)
	var me = self
	var a := spawn("po/shockwavearea", Vector3(CENTER_X, 0, 0), {
		"pct": prop(1, 87.0), "life_ms": life, "box": [-r, -ry, 0, r * 2.0, ry * 2.0, AREA_H],
		"hit_interval_ms": life / n, "max_hits": n,
		"on_update": func(o, _dt): me._hold(o),
		"on_end": func(o): me._explode(o)})
	a.set_buff_fx("area", {"loop": [{"ani": U.FX + "shockwavearea/area.ani", "ground": true}]})


## 第一段动画（hold1）播完后切到循环段 hold2（无攻击框，判定用固定 box）。
func _hold(o) -> void:
	if o.ani.finished and not o.vars.get("hold2", false):
		o.vars["hold2"] = true
		o.set_motion("po/animation/shockwaveareahold2")


func _explode(o) -> void:
	if owner == null or owner.world == null:
		return
	var e := U.spawn_at(self, "po/shockwavearea", o.pos, {
		"motion": "po/animation/shockwaveareaexplosion", "atk": "po/attackinfo/shockwaveareaexplosion",
		"pct": prop(2, 173.0), "max_hits": 1})
	var s := prop(4, 420.0) / 198.0
	owner.scale_object_boxes(e, s, 1.0, 1.0)
