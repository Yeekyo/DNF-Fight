extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 40 落雷符  指令：→↑ + Space   决斗场 Lv15，CD 20s，MP 322
## 数值：prop(0)=sd(1) 范围 500px；prop(1)=sd(2)×0.001 闪电间隔 1.5 秒；prop(2)=lv(2) 同时落下的闪电上限 3；
##       prop(3)=lv(1) 闪电魔法攻击力 269%；prop(4)=lv(0)×0.001 持续 10 秒；prop(5)=lv(3) 落雷符 HP 10411。
## obj：po/thunderbolttalisman：出现 thunderbolttalisman1 后贴地法阵 thunderbolttalismanfloor1；闪电是程序生成
##      （原版 obj 没有攻击信息）：每隔 prop(1) 秒对范围内最多 prop(2) 个敌人各落一道雷（thunderbolttalismankiri1 + 火花），
##      光属性魔法攻击（估：击倒 / 小浮空按普通受击处理）。
## 估：放置距离、雷的攻击属性、范围纵深比例。

const PLACE_DX := 300.0   # 估
const DEPTH_RATIO := 0.3  # 估
const BOLT := {"attack_type": "magic", "element": "light", "reaction": "damage", "push_aside": 50, "lift_up": 80}  # 估


func on_start() -> void:
	begin_throw()


func on_ani_end() -> void:
	if not throw_ani_end():
		finish()


func on_throw() -> void:
	var p := spawn("po/thunderbolttalisman", Vector3(PLACE_DX, 0, 0), {"life_ms": prop(4, 10.0) * 1000.0,
		"hp": prop(5, 10411.0), "body_box": [-20, -10, 0, 40, 20, 90]})
	p.info = null
	p.vars["acc"] = 0.0
	var me = self
	p.on_update_cb = func(o, dt):
		if o.ani.finished and not o.vars.get("floor", false):
			o.vars["floor"] = true
			o.set_motion("po/animation/thunderbolttalismanfloor1")
		o.vars["acc"] = float(o.vars["acc"]) + dt
		if float(o.vars["acc"]) >= me.prop(1, 1.5) * 1000.0:
			o.vars["acc"] = 0.0
			me._bolts(o)


func _bolts(o) -> void:
	var r := prop(0, 500.0) / 2.0
	var n := 0
	for t in enemies_in(o.pos, r, r * DEPTH_RATIO):
		if n >= int(prop(2, 3.0)):
			break
		n += 1
		var at: Vector3 = Vector3(t.pos.x, t.pos.y, 0.0)
		# 落雷处：符咒碎裂 kiri1 + 发光 kiri2 + 碎符 kirieffect，闪电火花 spark + 法阵圈 circle（原版成对 / 同时长图层，后三者估）
		for fx in ["thunderbolttalismankiri1", "thunderbolttalismankiri2", "thunderbolttalismankirieffect",
				"thunderbolttalismanspark", "thunderbolttalismancircle"]:
			owner.world.play_fx("passiveobject/character/priest/animation/%s.ani" % fx, at, owner.facing)
		if owner.world != null and not t.is_invincible():
			owner.world.apply_hit(owner, t, info_from(BOLT, prop(3, 269.0)), o)
