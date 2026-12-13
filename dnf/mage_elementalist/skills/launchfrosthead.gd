extends "res://dnf/mage_elementalist/mage_skill.gd"
## 16 冰霜雪人  指令：↓ + Z   决斗场 Lv25，CD 1s，读条 500ms（蓄气型，冰属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 持续时间 2.262~3.393s；prop(2) 诱导性比率 158%；
##       prop(3)/prop(4) 魔法攻击力 130% + 22；prop(5)/prop(6) 满蓄气 259% + 22；prop(7)~prop(8) 大小 141.4~169.7%；
##       prop(9)~prop(12) 减速 2s / 移速 -31.9% / 攻速 -10.6% / Lv59；prop(13)~prop(15) 冰冻 0.2% / 1.828s / Lv59；
##       蓄气时间上限 = sd(5)×0.001 = 0.6s。
## obj：po/launchfrosthead（LaunchFrostHead / LaunchFrostHeadJump.ani，攻击框随动画；atk launchfrosthead 冰属性）。
## 原版：发射一个冰霜雪人，一蹦一跳地追踪最近的敌人，命中后消失并使敌人减速（低几率冰冻）。
## 实现：跳跃动画 + 追踪（转向速度 ∝ 诱导性比率）；命中即消失。
## 未实现：减速/冰冻异常状态（公共内核没有异常状态系统）。
## 估：SPEED、TURN、跳跃高度与周期。

const SPEED := 230.0      # 估：px/s
const TURN := 2.2         # 估：基础转向角速度 rad/s（× 诱导性比率）
const HOP_MS := 360.0     # 估：一跳周期
const HOP_H := 28.0       # 估：跳跃高度


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2
	charge_max_ms = sd(5, 600.0)
	element = "water"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var me = self
	var turn := TURN * prop(2, 100.0) / 100.0
	var p := spawn("po/launchfrosthead", Vector3(30, 0, 0), {
		"motion": "po/animation/launchfrostheadjump",
		"vel": Vector3(SPEED, 0, 0), "life_ms": by_charge(prop(0, 2.2), prop(1, 3.4)) * 1000.0,
		"pct": by_charge(prop(3), prop(5)), "fixed": by_charge(prop(4), prop(6)), "pierce": false,
		"on_hit": func(_o, t, _d):
			me.try_status(t, 100.0, "slow", me.prop(9, 2.0) * 1000.0, {"move": me.prop(10, 31.9), "attack": me.prop(11, 10.6)})
			me.try_status(t, me.prop(13, 0.2), "freeze", me.prop(14, 1.8) * 1000.0),
		"on_update": func(o, dt):
			var t = me.nearest_enemy(o.pos)
			var dir := Vector2(o.vel.x, o.vel.y)
			if t != null:
				var want := Vector2(t.pos.x - o.pos.x, t.pos.y - o.pos.y)
				if want.length() > 1.0:
					var da := wrapf(want.angle() - dir.angle(), -PI, PI)
					dir = dir.rotated(clampf(da, -turn * dt / 1000.0, turn * dt / 1000.0))
			dir = dir.normalized() * SPEED
			o.vel.x = dir.x
			o.vel.y = dir.y
			if absf(dir.x) > 1.0:
				o.facing = 1 if dir.x > 0.0 else -1
			o.pos.z = 12.0 + absf(sin(o.t_ms / HOP_MS * PI)) * HOP_H,
	})
	scale_obj_boxes(p, by_charge(prop(7, 140.0), prop(8, 170.0)) / 100.0)
