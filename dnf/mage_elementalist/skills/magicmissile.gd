extends "res://dnf/mage_elementalist/mage_skill.gd"
## 11 魔法星弹  指令：无（快捷栏释放）  决斗场 Lv20，CD 1.1s，读条 420ms
## 数值：prop(0) 飞行距离 px（lv2×0.4≈371.6），prop(1) 魔法攻击力 %（lv0=132），prop(2) 固定伤害（lv4=138），
##       基本穿刺力 = sd(4) = 70%（level property 第 4 项指向 [static data][4]）。
## obj：po/magicmissile（MagicMissile.ani 循环，自带攻击框；atk po/attackinfo/magicmissile，[piercing power] 100）。
## 原版：单手挥出一颗魔法星弹向前飞，飞行中可用 ↑↓ 调整方向。
## 读条/释放动作：throw motion 1（onehandthrow1/2），第 2 帧放出（估）。
## 估：SPEED、STEER_VY、发射高度；穿刺：命中后按 70% 几率继续飞行（随机）。

const SPEED := 550.0     # 估：px/s
const STEER_VY := 160.0  # 估：方向键调整的纵深速度 px/s


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var life := prop(0, 370.0) / SPEED * 1000.0
	var me = self
	spawn("po/magicmissile", Vector3(30, 0, 55), {
		"vel": Vector3(SPEED, 0, 0), "life_ms": life, "pct": prop(1), "fixed": prop(2), "pierce": true, "max_hits": 1,
		"on_update": func(o, _dt): o.vel.y = me.owner.inp.axis_y() * STEER_VY,
		"on_hit": func(o, _t, _d):
			if me.rng().randf() * 100.0 >= me.sd(4, 70.0):
				o.kill(),
	})
