extends "res://dnf/mage_elementalist/mage_skill.gd"
## 18 暗影夜猫  指令：←→ + Z   决斗场 Lv25，CD 1.5s，读条 600ms（蓄气型，暗属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 速度增加率 41.4~91.4%；prop(2)~prop(3) 射程 268~403px；
##       prop(4)/prop(5) 魔法攻击力 82% + 20；prop(6)/prop(7) 满蓄气 164% + 41；prop(8)~prop(9) 大小 120.7~132.8；
##       蓄气时间上限 = sd(1)×0.001 = 0.6s。
## obj：po/launchblackcat（[etc motion]：Shoot1 → MoveGo1(循环) → Turn1 → MoveReturn1(循环) → Return1，*1 层带攻击框）；
##      atk launchblackcat（暗属性）。
## 原版：夜猫向前扑出一段距离后折返，去程、回程各可命中一次（最多 2 次）。
## 估：BASE_SPEED（速度基数，× (1+速度增加率)）、发射高度；大小比率按 /100 当倍率（说明里没有 % 号，估）。

const BASE_SPEED := 260.0  # 估：px/s
const H := 25.0            # 估


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2
	charge_max_ms = sd(1, 600.0)
	element = "dark"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var me = self
	var spd := BASE_SPEED * (1.0 + by_charge(prop(0), prop(1)) / 100.0)
	var rng := by_charge(prop(2, 268.0), prop(3, 403.0))
	var size := by_charge(prop(8, 120.0), prop(9, 133.0)) / 100.0
	var p := spawn("po/launchblackcat", Vector3(20, 0, H), {
		"motion": "po/animation/launchblackcatshoot1", "vel": Vector3(spd, 0, 0), "life_ms": 6000.0,
		"pct": by_charge(prop(4), prop(6)), "fixed": by_charge(prop(5), prop(7)), "max_hits": 1,
		"on_update": func(o, dt): me._cat_update(o, dt, spd, rng, size),
	})
	p.vars["state"] = "go"
	p.vars["dist"] = 0.0
	scale_obj_boxes(p, size)


func _cat_update(o, dt: float, spd: float, rng: float, size: float) -> void:
	var st: String = o.vars["state"]
	match st:
		"go":
			if o.ani.finished and o.ani.rel.ends_with("shoot1"):
				set_obj_motion(o, "po/animation/launchblackcatmovego1", size)
			o.vars["dist"] = float(o.vars["dist"]) + spd * dt / 1000.0
			if float(o.vars["dist"]) >= rng:
				o.vars["state"] = "turn"
				o.vel = Vector3.ZERO
				set_obj_motion(o, "po/animation/launchblackcatturn1", size)
				o.hit_count.clear()  # 回程可再命中一次
		"turn":
			if o.ani.finished:
				o.vars["state"] = "back"
				o.facing = -o.facing
				set_obj_motion(o, "po/animation/launchblackcatmovereturn1", size)
		"back":
			var dx: float = owner.pos.x - o.pos.x
			o.vel = Vector3(signf(dx) * spd, (owner.pos.y - o.pos.y) * 3.0, 0)
			if absf(dx) < 20.0:
				o.vars["state"] = "end"
				o.vel = Vector3.ZERO
				set_obj_motion(o, "po/animation/launchblackcatreturn1", size)
		"end":
			if o.ani.finished:
				o.kill()
