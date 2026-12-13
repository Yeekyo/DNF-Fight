extends "res://dnf/priest_crusader/crusader_skill.gd"
## 43 纯白之刃  指令：↑→ + Z   决斗场 Lv30，CD 2s，MP 139
## 数值：lv(1) 发动速度 +30%；lv(0) 魔法攻击力 178% + lv(3) 178；lv(2) 敌人僵直时间比率 150%。
## ani：bladeofpurewhite（10 帧 700ms，第 5~8 帧攻击框）；atk bladeofpurewhite（光属性魔法、硬直）。
## 实现：动作速度 ×(1+30%)；命中后目标硬直时间 ×150%（只对站立硬直生效）。
## 光效：character/priest/effect/animation/bladeofpurewhite/cast1、cast2（起手）、blade（第 5 帧十字刃）、hit / hit1 / hit2（命中处）。

func setup() -> void:
	turn_on_start = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	var a := play("bladeofpurewhite")
	a.speed *= 1.0 + lv(1, 30.0) / 100.0
	set_attack("bladeofpurewhite", lv(0, 178.0), lv(3, 178.0))
	owner.fx_once({"ani": fx_path("bladeofpurewhite/cast1")})
	owner.fx_once({"ani": fx_path("bladeofpurewhite/cast2")})


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 5:
		owner.fx_once({"ani": fx_path("bladeofpurewhite/blade")})


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	if target.state == DnfCharacter.State.HIT:
		target.hitstun_ms *= lv(2, 150.0) / 100.0
	var at: Vector3 = Vector3(target.pos.x, target.pos.y, 0.0)
	for n in ["hit", "hit1", "hit2"]:
		owner.world.play_fx(fx_path("bladeofpurewhite/" + n), at, owner.facing)
