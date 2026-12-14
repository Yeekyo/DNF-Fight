extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 100 黑暗切割  指令：←→ + Z   决斗场 Lv10，CD 7s，MP 95（蓄气）
## 数值：prop(0)~prop(1)=lv(0)~lv(1) 近身魔法攻击力 162~195%；prop(2)=lv(2) 刀刃魔法攻击力 97%；prop(3)=sd(0)×0.001 蓄气上限 0.42 秒。
## ani：cuttingdarknesscharge（单帧 90ms，按住 Z 停在此帧蓄气）→ cuttingdarknesssmash / 满蓄气 cuttingdarknessfullsmash
##      （各 5 帧 660ms，第 1~3 帧攻击），atk attackinfo/cuttingdarkness（魔法、横推 300 浮空 100）。
## obj：po/cuttingdarkness（刀刃：cutting_darkness_dodge 4 帧 320ms 全程攻击），出手帧向前飞出。
## 光效：character/priest/effect/animation/cuttingdarkness/charge（蓄气）、huda_smash_*、stronglcut-*（挥出）。
##       手中符咒：蓄气期间循环 huda_charge_normal + huda_charge_dodge（单帧 90ms = charge 动作）；
##       挥出时 huda_smash_normal + huda_smash_dodge（5 帧 450ms，符咒图第 1~5 帧接续）；
##       满蓄 stronglcut-normal 与 stronglcut-dodge 成对（normal 只有第 1~3 帧有图，dodge 全程）。
## 估：刀刃速度 BLADE_SPEED、出手帧。

const BLADE_SPEED := 800.0   # 估
const HUDA_KEY := "cuttingdarkness_huda"

var _charge := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_charge = 0.0
	play("cuttingdarknesscharge")
	owner.fx_once({"ani": fx_path("cuttingdarkness/charge")})
	owner.set_buff_fx(HUDA_KEY, {"loop": [{"ani": fx_path("cuttingdarkness/huda_charge_normal")},
		{"ani": fx_path("cuttingdarkness/huda_charge_dodge")}]})


func on_update(_dt: float) -> void:
	if phase == 0:
		_charge = clampf(t_ms / maxf(1.0, prop(3, 0.42) * 1000.0), 0.0, 1.0)
		if not skill_key_held() or _charge >= 1.0:
			_smash()


func on_ani_end() -> void:
	if phase == 0:
		if skill_key_held() and _charge < 1.0:
			owner.ani.set_frame(0)   # 继续蓄气（单帧停住）
			return
		_smash()
	else:
		finish()


func _smash() -> void:
	phase = 1
	var full := _charge >= 1.0
	play("cuttingdarknessfullsmash" if full else "cuttingdarknesssmash")
	set_attack("cuttingdarkness", lerpf(prop(0, 162.0), prop(1, 195.0), _charge))
	owner.fx_once({"ani": fx_path("cuttingdarkness/stronglcut-normal" if full else "cuttingdarkness/normalcut-dodge")})
	if full:
		owner.fx_once({"ani": fx_path("cuttingdarkness/stronglcut-dodge")})
	owner.clear_buff_fx(HUDA_KEY)
	owner.fx_once({"ani": fx_path("cuttingdarkness/huda_smash_normal")})
	owner.fx_once({"ani": fx_path("cuttingdarkness/huda_smash_dodge")})


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 1:
		spawn("po/cuttingdarkness", Vector3(60, 0, 55), {"pct": prop(2, 97.0), "vel": Vector3(BLADE_SPEED, 0, 0),
			"max_hits": 1})


func on_end(_interrupted: bool) -> void:
	owner.clear_buff_fx(HUDA_KEY)
