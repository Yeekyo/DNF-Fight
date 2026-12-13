extends "res://dnf/priest_crusader/crusader_skill.gd"
## 84 天启之珠（觉醒）  指令：↑↑↓↓ + Z   决斗场 Lv1，CD 170s（开局冷却 90s），MP 1000，施放 1 秒
## 数值（决斗场 [level info]）：lv(0)/lv(1) 力量 / 智力 +54；lv(2)/lv(3) 物防 / 魔防 +675；lv(4)×0.1 攻速 +2.5%；lv(5)×0.1 移速 +2.5%；
##       lv(6) 光线魔法攻击力 10（固定）；lv(7) 最后一击 403（固定）；lv(9) Buff 范围 800px；lv(10) 攻击范围 600px；
##       lv(11)×0.001 Buff 时间 10 秒；lv(12)×0.001 攻击时间 5 秒；lv(13)×0.001 多段间隔 0.3 秒。
## 原版说明：施放光之珠，光之珠存在期间队员各项属性上升；经过一定时间后变成暗之珠，发射强威力光线攻击敌人。
## 动作：animation/apocalypse（1000ms，第 5 帧 600ms 收势）；光效 character/priest/effect/animation/apocalypse/cast1、cast2。
## obj po/apocalypse（只有 etc motion，原版由程序切换）：appear1/appear2（出现）→ 光之珠 lightball1~7 + 脚下 lightarea + lightparticle
##      → change1~3（转变）→ 暗之珠 darkball1~4 + darkarea + darksmoke，暗光线 darklaser2 / 命中 hit（atk apocalypse，每 0.3 秒）
##      → 爆炸 darkexp1/2 + hitfinish（etc attack info apocalypsefinish：击倒）→ disappear。
## 实现：光之珠阶段给自己 Buff（1v1 没有队员；整段生效，不按 800px 范围判定，估）；暗之珠阶段每 0.3 秒对攻击范围（半径 = 600/2）内
##       敌人程序结算光线伤害，结束时范围内敌人吃最后一击。力量 / 智力按 10 点 ≈ 1% 换算（估）。
## 估：光之珠的位置（施放者身前 40px、离地 HEIGHT）、范围纵深比例 DEPTH。

const HEIGHT := 140.0
const DEPTH := 0.4
const APPEAR_MS := 990.0
const CHANGE_MS := 400.0
const EXP_MS := 960.0
const VANISH_MS := 560.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("apocalypse", "cast")
	owner.fx_once({"ani": fx_path("apocalypse/cast1")})
	owner.fx_once({"ani": fx_path("apocalypse/cast2")})
	owner.super_armor_ms = maxf(owner.super_armor_ms, 1000.0)


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 5 and phase == 0:
		phase = 1
		_spawn_orb()


func _spawn_orb() -> void:
	var buff_ms := lv(11, 10000.0)
	var atk_ms := lv(12, 5000.0)
	var t_dark := APPEAR_MS + buff_ms
	var t_atk := t_dark + CHANGE_MS
	var t_exp := t_atk + atk_ms
	var p := spawn("po/apocalypse", Vector3(40, 0, HEIGHT), {"motion": "po/animation/apocalypse/appear2",
		"life_ms": t_exp + EXP_MS + VANISH_MS})
	p.info = null
	p.fx_once({"ani": po_fx("apocalypse/appear1")})
	p.vars["stage"] = 0
	p.vars["acc"] = 0.0
	_buff(buff_ms + APPEAR_MS)
	var me = self
	p.on_update_cb = func(o, dt):
		var st: int = o.vars["stage"]
		if st == 0 and o.t_ms >= APPEAR_MS:
			o.vars["stage"] = 1
			o.set_motion("po/animation/apocalypse/lightball7")
			o.ani.loop = true
			var layers := []
			for k in 6:
				layers.append({"ani": po_fx("apocalypse/lightball%d" % (k + 1))})
			layers.append({"ani": po_fx("apocalypse/lightarea"), "ground": true})
			layers.append({"ani": po_fx("apocalypse/lightparticle")})
			o.set_buff_fx("orb", {"loop": layers})
		elif st == 1 and o.t_ms >= t_dark:
			o.vars["stage"] = 2
			o.clear_buff_fx("orb")
			o.set_motion("po/animation/apocalypse/change2")
			o.fx_once({"ani": po_fx("apocalypse/change1")})
			o.fx_once({"ani": po_fx("apocalypse/change3")})
		elif st == 2 and o.t_ms >= t_atk:
			o.vars["stage"] = 3
			o.set_motion("po/animation/apocalypse/darkball1")
			o.ani.loop = true
			o.set_buff_fx("orb", {"loop": [{"ani": po_fx("apocalypse/darkball2")}, {"ani": po_fx("apocalypse/darkball3")},
				{"ani": po_fx("apocalypse/darkball4")}, {"ani": po_fx("apocalypse/darkarea"), "ground": true},
				{"ani": po_fx("apocalypse/darksmoke"), "back": true}, {"ani": po_fx("apocalypse/darklaser2")}]})
		elif st == 3:
			o.vars["acc"] = float(o.vars["acc"]) + dt
			if float(o.vars["acc"]) >= me.lv(13, 300.0):
				o.vars["acc"] = 0.0
				me._ray(o, false)
			if o.t_ms >= t_exp:
				o.vars["stage"] = 4
				o.clear_buff_fx("orb")
				o.set_motion("po/animation/apocalypse/darkexp1")
				o.fx_once({"ani": po_fx("apocalypse/darkexp2")})
				me._ray(o, true)
		elif st == 4 and o.t_ms >= t_exp + EXP_MS:
			o.vars["stage"] = 5
			o.set_motion("po/animation/apocalypse/disappear")


func _ray(o, final: bool) -> void:
	var r := lv(10, 600.0) / 2.0
	var info := make_info("po/attackinfo/apocalypsefinish" if final else "po/attackinfo/apocalypse", 0.0,
		lv(7, 403.0) if final else lv(6, 10.0))
	for t in enemies_in(Vector3(o.pos.x, o.pos.y, 0), r, r * DEPTH):
		if strike(t, info) > 0:
			owner.world.play_fx(po_fx("apocalypse/hitfinish" if final else "apocalypse/hit"),
				Vector3(t.pos.x, t.pos.y, 60.0), o.facing)


func _buff(ms: float) -> void:
	var o = owner
	o.status.add_buff("buff_apocalypse", ms, {"phys_atk_pct": stat_to_pct(lv(0, 54.0)), "mag_atk_pct": stat_to_pct(lv(1, 54.0)),
		"attack_rate": 1.0 + lv(4, 25.0) * 0.1 / 100.0, "move_rate": 1.0 + lv(5, 25.0) * 0.1 / 100.0})
	stat_buff("apocalypse", ms, {"physical defense": lv(2, 675.0), "magical defense": lv(3, 675.0)})
	o.status.add_timer(ms, func(): o.clear_buff_fx("apocalypse"), "apocalypse_fx")
	o.set_buff_fx("apocalypse", {"loop": [{"ani": fx_path("auraoffaith/buff1")}, {"ani": fx_path("auraoffaith/buff2"), "back": true}]})
