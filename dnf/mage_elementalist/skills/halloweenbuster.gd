extends "res://dnf/mage_elementalist/mage_skill.gd"
## 27 杰克降临  指令：↑→→ + Z   决斗场 Lv10，CD 15s，读条 1s（蓄气型，火属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 巨型杰克爆弹大小 98.8~118.5%；prop(2)~prop(3) 爆弹魔法攻击力 68~135%；
##       prop(4)~prop(5) 冲击波魔法攻击力 270~541%；prop(6)~prop(7) 冲击波大小 107.8~118.5%；
##       蓄气时间上限 = sd(2)×0.001 = 1s。[static data] = [800, 200, 1000, 0, 0, 4, 0]。
## obj：po/halloweenbuster（HalloweenBuster1.ani 循环带攻击框，atk halloweenbuster）
##      + po/halloweenbustersub（冲击波，HalloweenBusterSub.ani 600ms 大攻击框，atk halloweenbustersub 击倒 lift 400）。
## 原版：巨型杰克爆弹沿对角线从空中落到前方一定距离处爆炸，落地时产生冲击波。
## 估：落点距离 = sd(1)=200px、下落速度 = sd(0)=800px/s（static data 含义未标注，按此解释）、起点高度 START_Z。

const START_Z := 300.0  # 估


func setup() -> void:
	cast_motion = "throw_3"
	release_frame = 1
	charge_max_ms = sd(2, 1000.0)
	element = "fire"


func on_release() -> void:
	var me = self
	var land_x := sd(1, 200.0)
	var spd := sd(0, 800.0)
	var start := Vector3(land_x - START_Z * 0.67, 0, START_Z)  # 估：约 56° 斜线
	var v := (Vector3(land_x, 0, 0) - start).normalized() * spd
	var p := spawn("po/halloweenbuster", start, {
		"vel": v, "life_ms": 3000.0, "pct": by_charge(prop(2), prop(3)),
		"on_update": func(o, _dt):
			if o.pos.z <= 0.0:
				o.pos.z = 0.0
				o.kill(),
		"on_end": func(o): me._shock(o.pos),
	})
	scale_obj_boxes(p, by_charge(prop(0, 99.0), prop(1, 118.0)) / 100.0)


func on_start() -> void:
	begin_cast()


func _shock(at: Vector3) -> void:
	var p := spawn_at("po/halloweenbustersub", Vector3(at.x, at.y, 0), owner.facing, {"pct": by_charge(prop(4), prop(5))})
	scale_obj_boxes(p, by_charge(prop(6, 108.0), prop(7, 118.0)) / 100.0)
