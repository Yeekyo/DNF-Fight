extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 41 星落打  指令：↑↑ + Z   决斗场 Lv15，CD 15s，MP 201（蓄气）
## 数值：prop(0)~prop(1) = lv(1)~lv(2) 挥击物理攻击力 293~587%（未蓄气~满蓄气）；sd = [20, 500, 100, …]。
## ani：homeruncharge（4 帧，第 3 帧 2500ms 由程序控制 = 蓄气中，按住 Z 蓄气，松开或到上限挥出）→
##      homerunsmash（8 帧 570ms，第 1~4 帧攻击框，atk homerunsmash：击倒、上挑方向）。
##      homerungrab / homerunhit 是“抓住后挥击”的另一分支（后期版本强化），本实现不用。
## 原版表现：被打中的人像棒球一样被打飞到远处（STAR_HIT）。
## 估：蓄气上限 CHARGE_MS（取 sd(1)=500 → 0.5 秒）、击飞力度随蓄气 PUSH / LIFT。

const PUSH := Vector2(350.0, 700.0)   # 估：未蓄气~满蓄气 横推
const LIFT := Vector2(250.0, 450.0)   # 估：上挑

var _charge := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_charge = 0.0
	vars.erase("hold_t")
	play("homeruncharge")
	# 蓄气尘土：dust1（under 层，贴地）+ dust2（upper 层，画在身前），同 9 帧 1040ms 成对
	owner.fx_once({"ani": fx_path("homerun/dust1"), "ground": true})
	owner.fx_once({"ani": fx_path("homerun/dust2")})


func on_update(_dt: float) -> void:
	if phase == 0 and owner.ani.index >= 3:
		if not vars.has("hold_t"):
			vars["hold_t"] = t_ms
		var held := t_ms - float(vars["hold_t"])
		_charge = clampf(held / maxf(1.0, sd(1, 500.0)), 0.0, 1.0)
		if not skill_key_held() or _charge >= 1.0:
			_swing()


func on_ani_end() -> void:
	if phase == 0:
		_swing()
	else:
		finish()


func _swing() -> void:
	phase = 1
	play("homerunsmash")
	var a := set_attack("homerunsmash", lerpf(prop(0, 293.0), prop(1, 587.0), _charge))
	a.push_aside = lerpf(PUSH.x, PUSH.y, _charge)
	a.lift_up = lerpf(LIFT.x, LIFT.y, _charge)
	owner.fx_once({"ani": fx_path("homerun/smash")})
