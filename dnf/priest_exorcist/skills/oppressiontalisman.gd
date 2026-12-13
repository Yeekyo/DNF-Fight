extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 39 压制符  指令：→↓ + Space   决斗场 Lv19，CD 30s，MP 150
## 数值：prop(0)=lv(0)×0.001 持续 16 秒；prop(1)=sd(1) 效果范围 500px；prop(2)=lv(1)×0.1 移速 −61.2%；
##       prop(3)=lv(2)×0.1 跳跃力 −19.3%；prop(4)=lv(3)×0.1 命中 −7.2%；prop(5)=lv(4) 压制符 HP 11372。
## obj：po/oppressiontalisman：出现 oppressiontalisman1（870ms）后贴地法阵 oppressiontalismanfloor1（循环）；
##      原版是“可被打掉的符咒”，范围内敌人减速（programmatic，无攻击信息）。放在前方 sd(0)=700px 内（估：取 300px）。
## 实现：符咒物件带 HP（可被攻击打掉），存续期间每 REFRESH_MS 给范围内敌人刷新 600ms 的减速（slow：move / jump），
##       离开范围很快恢复。命中降低未实现（内核没有命中判定）。估：放置距离、刷新间隔、范围纵深比例。

const PLACE_DX := 300.0   # 估
const REFRESH_MS := 300.0
const DEPTH_RATIO := 0.3  # 估：范围纵深 = 半径 × 0.3


func on_start() -> void:
	begin_throw()


func on_ani_end() -> void:
	if not throw_ani_end():
		finish()


func on_throw() -> void:
	var p := spawn("po/oppressiontalisman", Vector3(PLACE_DX, 0, 0), {"life_ms": prop(0, 16.0) * 1000.0,
		"hp": prop(5, 11372.0), "body_box": [-20, -10, 0, 40, 20, 90]})
	p.info = null
	p.vars["acc"] = 0.0
	var me = self
	p.on_update_cb = func(o, dt):
		if o.ani.finished and not o.vars.get("floor", false):
			o.vars["floor"] = true
			o.set_motion("po/animation/oppressiontalismanfloor1")
		o.vars["acc"] = float(o.vars["acc"]) + dt
		if float(o.vars["acc"]) >= REFRESH_MS:
			o.vars["acc"] = 0.0
			var r: float = me.prop(1, 500.0) / 2.0
			for t in me.enemies_in(o.pos, r, r * DEPTH_RATIO):
				t.apply_status("slow", REFRESH_MS * 2.0, {"move": me.prop(2, 61.2)}, me.owner)
				t.status.add_buff("_oppression_jump", REFRESH_MS * 2.0, {"jump_power_pct": -me.prop(3, 19.3)}, true)
