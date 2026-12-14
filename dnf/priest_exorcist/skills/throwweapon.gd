extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 50 巨旋风  指令：↑→ + Z   决斗场 Lv10，CD 10s，MP 146
## 数值：prop(0)=lv(0) 近身 73%；prop(1)=lv(1) 远端 46%；prop(2)=sd(2)×0.001 多段间隔 0.3 秒；sd(0)=600、sd(1)=1200。
## ani：throwweaponready（210ms）→ throwweaponswing（280ms，全程攻击 = 近身旋转）→ throwweaponthrow（610ms，第 0~2 帧攻击）。
## obj：po/throwweapon（武器旋转飞出，weapon 循环 240ms，全程攻击，atk throwweaponmove），飞完后 disappear。
## 实现：近身阶段用 attackinfo/throwweapon（73%），出手时生成飞行武器（46%，每 0.3 秒一段），飞 sd(0)=600px，存活 sd(1)=1.2 秒。
## 潜龙（驱魔师被动 chargeweapon，见 chargeweapon.gd）：旋转阶段按住技能键继续旋转蓄气，上限 0.3 秒，蓄满 2 秒后自动抛出；
##   近身 ×(1+10%×比例)、远端 ×(1+10%×比例)、飞行距离 ×(1+20%×比例)、飞到尽头后原地旋转 0.4 秒×比例；
##   蓄满：霸体（到技能结束）+ 多旋转 1 次后再抛出，刀光换成蓄气版 throwweapon/chargeswing（throw2 图前 4 帧 = swing）
##   与 chargethrow（throw2 图后 6 帧 = throw）。
## 普通版刀光 throwweapon/normal 目前由 skill_fx 挂在 throwweaponthrow 上（蓄满时会和蓄气版叠在一起）；
##   提案把那条 skill_fx 删掉、改由本脚本按蓄气条件播放，合并后把 NORMAL_FX_IN_SCRIPT 改成 true。
## 估：飞行速度 = 射程 / 存活时间、是否返回（这里只飞出不返回）、蓄气加成线性、原地旋转（到射程后速度归零）。

const NORMAL_FX_IN_SCRIPT := true

var _w = null
var _cw = null
var _charging := false
var _charge_ms := 0.0
var _ratio := 0.0
var _full := false
var _extra_spin := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_w = null
	_cw = owner.skill("chargeweapon")
	_charging = false
	_charge_ms = 0.0
	_ratio = 0.0
	_full = false
	_extra_spin = false
	play("throwweaponready")


func on_update(dt: float) -> void:
	if _full:
		owner.super_armor_ms = maxf(owner.super_armor_ms, 100.0)
	if not _charging:
		return
	_charge_ms += dt
	var mx: float = _cw.charge_max_ms("throw")
	if not _full and _charge_ms >= mx:
		_full = true
		_cw.show_charge(true)
	if (_full and _charge_ms - mx >= _cw.auto_release_ms()) or not skill_key_held():
		_charging = false
		_cw.hide_charge()
	_ratio = clampf(_charge_ms / mx, 0.0, 1.0)


func _near_pct() -> float:
	var m := 1.0
	if _cw != null:
		m += _cw.prop(11, 10.0) * _ratio / 100.0
	return prop(0, 73.0) * m


func _swing() -> void:
	play("throwweaponswing")
	set_attack("throwweapon", _near_pct())
	if _full:
		owner.fx_once({"ani": fx_path("throwweapon/chargeswing")})


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			_swing()
			if _cw != null and skill_key_held():
				_charging = true
				_charge_ms = 0.0
				_cw.show_charge(false)
		1:
			if _charging:
				_swing()   # 按住：继续旋转蓄气
				return
			if _full and not _extra_spin:
				_extra_spin = true
				_swing()   # 蓄满：多旋转 1 次
				return
			phase = 2
			_throw()
		_:
			finish()


func _throw() -> void:
	play("throwweaponthrow")
	set_attack("throwweapon", _near_pct())
	if _full:
		owner.fx_once({"ani": fx_path("throwweapon/chargethrow")})
	elif NORMAL_FX_IN_SCRIPT:
		owner.fx_once({"ani": fx_path("throwweapon/normal")})
	var far := prop(1, 46.0)
	var dist := sd(0, 600.0)
	var fly_ms := sd(1, 1200.0)
	var spin_ms := 0.0
	if _cw != null:
		far *= 1.0 + _cw.prop(12, 10.0) * _ratio / 100.0
		dist *= 1.0 + _cw.prop(13, 20.0) * _ratio / 100.0
		spin_ms = _cw.prop(14, 0.4) * 1000.0 * _ratio
	var params := {"pct": far, "life_ms": fly_ms + spin_ms,
		"vel": Vector3(dist / (fly_ms / 1000.0), 0, 0), "hit_interval_ms": prop(2, 0.3) * 1000.0}
	if spin_ms > 0.0:
		params["on_update"] = func(o, _dt):
			if o.t_ms >= fly_ms:
				o.vel = Vector3.ZERO   # 飞到尽头：原地旋转
	_w = spawn("po/throwweapon", Vector3(50, 0, 60), params)
	_w.on_end_cb = func(o):
		o.world.play_fx("passiveobject/character/priest/animation/throwweapon/disappear.ani", o.pos, o.facing)


func on_end(_interrupted: bool) -> void:
	if _cw != null:
		_cw.hide_charge()
	_charging = false


## 探针用。
func charge_debug() -> Dictionary:
	return {"ratio": _ratio, "full": _full, "extra": _extra_spin, "w": _w}
