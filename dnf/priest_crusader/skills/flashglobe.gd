extends "res://dnf/priest_crusader/crusader_skill.gd"
## 28 圣光球  指令：→→ + Z   决斗场 Lv20，CD 20s，MP 329，施放 0.5 秒
## 数值：prop(0)=lv(2)×0.001 持续 3 秒；prop(1)=sd(1)×0.001 多段间隔 0.5 秒；prop(2)=lv(0) 魔法攻击力 85（固定）；
##       prop(3)=lv(1) 爆炸魔法攻击力 623（固定）；prop(4)=sd(2) 眩晕范围 600px；prop(5)=lv(4)×0.001 眩晕 3.017 秒；prop(6)=lv(3) 眩晕 Lv74。
## obj po/flashglobe：飞行 beforedodge（发光层，带攻击框）+ beforenormal（本体层）+ floor（地面光影）；
##      停下后 delay（560ms 聚光）→ 爆炸 afterdodge（第 3~6 帧攻击框，etc attack info flashglobeexplosion：击倒）+ afternormal。
## 实现：光球缓慢前进 3 秒，每 0.5 秒对同一目标造成一次伤害；然后原地聚光、爆炸，并让范围内（半径 = 眩晕范围 / 2）敌人眩晕（几率 100%，估）。
## 动作：chr 的施放动作（throw 1-1）。估：前进速度 SPEED、光球离地高度 HEIGHT、生成距离。

const SPEED := 150.0       # 估：“缓慢向前”
const HEIGHT := 60.0       # 估：动画以中心为原点，抬到身体高度
const SPAWN := Vector3(80, 0, HEIGHT)
const DELAY_MS := 560.0    # delay 动画长度
const EXP_ATK_MS := 560.0  # afterdodge 第 3 帧（攻击帧）开始时刻


func setup() -> void:
	turn_on_start = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_1-1", 0, "cast")


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		_launch()
		var m: String = owner.motion("throw_1-2")
		if m != "":
			play(m, "cast")
			return
	finish()


func _launch() -> void:
	var travel := prop(0, 3.0) * 1000.0
	var p := spawn("po/flashglobe", SPAWN, {"vel": Vector3(SPEED, 0, 0), "life_ms": travel + DELAY_MS + 1260.0,
		"pct": 0.0, "fixed": prop(2, 85.0), "hit_interval_ms": prop(1, 0.5) * 1000.0})
	p.ani.loop = true
	p.set_buff_fx("globe", {"loop": [{"ani": po_fx("flashglobe/beforenormal"), "back": true},
		{"ani": po_fx("flashglobe/floor"), "ground": true}]})
	p.vars["stage"] = 0
	var me = self
	p.on_update_cb = func(o, _dt):
		var st: int = o.vars["stage"]
		if st == 0 and o.t_ms >= travel:
			o.vars["stage"] = 1
			o.vel = Vector3.ZERO
			o.set_motion("po/animation/flashglobe/delay")
			o.info = null
			o.clear_buff_fx("globe")
		elif st == 1 and o.t_ms >= travel + DELAY_MS:
			o.vars["stage"] = 2
			o.info = DnfAttackInfo.from_file(me.owner.cid, "po/attackinfo/flashglobeexplosion")
			o.info.power(0.0, me.prop(3, 623.0))
			o.info.source = me.key
			o.set_motion("po/animation/flashglobe/afterdodge")
			o.fx_once({"ani": po_fx("flashglobe/afternormal"), "back": true})
		elif st == 2 and o.t_ms >= travel + DELAY_MS + EXP_ATK_MS:
			o.vars["stage"] = 3
			var r: float = me.prop(4, 600.0) / 2.0
			for t in me.enemies_in(Vector3(o.pos.x, o.pos.y, 0), r, r * 0.4):
				t.apply_status("stun", me.prop(5, 3.017) * 1000.0, {"level": me.prop(6, 74.0)}, me.owner)
