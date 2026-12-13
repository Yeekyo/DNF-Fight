extends "res://dnf/mage_elementalist/mage_skill.gd"
## 14 落花掌  指令：→→ + Z   决斗场 Lv10，CD 3s（蓄气型）
## 数值：prop(0) 攻击速度增加率 %（lv4×0.1=6.2）；prop(1)/prop(2) 直接物理攻击力 %（lv0=161）+ 固定（lv8=23）；
##       prop(3)/prop(4) 达蓄气上限时物理攻击力 %（lv1=201）+ 固定（lv9=34）；prop(5) 击飞力比率 %（lv2×0.25=115.5）；
##       prop(6)~prop(7) 间接物理攻击力 88~133% 武器物攻（被打飞的敌人撞到其他敌人，单挑无意义，未实现）；
##       蓄气时间上限 = sd(2)×0.001 = 0.5s（level property 第 9 项指向 [static data][2]）。
## ani：animation/handstrike（.[pvp] 版，第 7 帧 delay=10000 是蓄气保持帧，第 10~11 帧攻击框）；
##      满蓄气：animation/strengthhandstrike（同帧结构，攻击框更大）。atk：attackinfo/handstrike / strengthhandstrike（击倒）。
## 原版：按住 Z 蓄气，松开出掌把敌人打飞；蓄满后出强化掌。
## 估：BASE_PUSH / BASE_LIFT（.atk 无推力/浮空力，由程序给出）。

const HOLD := 7
const BASE_PUSH := 380.0  # 估
const BASE_LIFT := 140.0  # 估


func setup() -> void:
	charge_max_ms = sd(2, 500.0)


func on_start() -> void:
	phase = P_CUSTOM
	charge = 0.0
	vars["charging"] = false
	vars["charge_ms"] = 0.0
	var a := play("handstrike")
	a.speed *= 1.0 + prop(0) / 100.0
	_set_power("handstrike")
	owner.vel = Vector3.ZERO


func _set_power(rel: String) -> void:
	var info := set_attack(rel, by_charge(prop(1), prop(3)), by_charge(prop(2), prop(4)))
	info.knock(BASE_PUSH * prop(5, 100.0) / 100.0, BASE_LIFT)


func on_frame(i: int, _f: Dictionary) -> void:
	if i != HOLD or vars.get("strong", false):
		return
	if owner.inp.is_held(K.SKILL):
		vars["charging"] = true
		owner.ani.paused = true
	else:
		owner.ani.set_frame(HOLD + 1)


func on_tick(dt: float) -> void:
	if not vars.get("charging", false):
		return
	vars["charge_ms"] = float(vars["charge_ms"]) + dt
	charge = clampf(float(vars["charge_ms"]) / maxf(1.0, eff_charge_max()), 0.0, 1.0)
	if owner.inp.is_held(K.SKILL) and charge < 1.0:
		return
	vars["charging"] = false
	if charge >= 1.0:
		# 满蓄气：换强化掌动作（同帧结构）
		vars["strong"] = true
		var sp: float = owner.ani.speed
		play("strengthhandstrike").speed = sp
		owner.ani.set_frame(HOLD + 1)
		_set_power("strengthhandstrike")
	else:
		_set_power("handstrike")
		owner.ani.paused = false
		owner.ani.set_frame(HOLD + 1)
