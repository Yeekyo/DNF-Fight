extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 99 升天阵  指令：↓↑ + Z   决斗场 Lv20，CD 8s，MP 76
## 数值：prop(0)=lv(0) 魔法攻击力 89% + prop(1)=lv(1) 89；prop(2)=lv(2)×0.3333 浮空力比率 187%；prop(3)=lv(3) 攻击范围 251px；
##       sd(0)=500 有效距离。
## obj：po/risingarea：贴地法阵 circle（决斗场版 17 帧 1190ms，第 10~13 帧攻击 = 升天），etc 光效 circleeffect / mahoujin1~2。
## 实现：施放动作（chr throw 2：pray1 → pray2，估）出手时在前方 sd(0) 内最近敌人脚下生成（没有则前方 200px），
##       判定按范围缩放（以 BASE_RANGE 为 100%），浮空按比率放大。估：施放动作、基准范围、上挑基准。

const BASE_RANGE := 200.0  # 估
const LIFT := 300.0        # 估：浮空力比率 100%
const NO_TARGET_DX := 200.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_2-1", 0, "cast")


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.play_motion("throw_2-2", 0, "cast")
		var t = front_enemy(sd(0, 500.0))
		var dx: float = absf(t.pos.x - owner.pos.x) if t != null else NO_TARGET_DX
		var dy: float = (t.pos.y - owner.pos.y) if t != null else 0.0
		var p := spawn("po/risingarea", Vector3(dx, dy, 0), {"pct": prop(0, 89.0), "fixed": prop(1, 89.0), "max_hits": 1})
		p.scale_boxes(prop(3, 251.0) / BASE_RANGE, prop(3, 251.0) / BASE_RANGE, 1.0, false)
		if p.info != null:
			p.info.lift_up = LIFT * prop(2, 187.0) / 100.0
		owner.world.play_fx("passiveobject/character/priest/animation/risingarea/mahoujin1.ani", p.pos, owner.facing, {"ground": true})
	else:
		finish()
