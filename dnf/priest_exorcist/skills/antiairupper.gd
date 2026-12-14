extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 1 空斩打  指令：Z   决斗场 Lv10，CD 2s，MP 12
## 数值：prop(0)=lv(1)×0.2857 浮空力比率 147%；prop(1)=lv(0) 物理攻击力 158%；prop(2)=lv(2) 固定 +40。
## ani：animation/antiairupper（9 帧 780ms，第 2~5 帧攻击框）；atk attackinfo/antiairupper（击倒，方向上挑）。
## obj：po/antiairupperquake（「空斩打冲击波」，贴地，6 帧前 4 帧攻击框）、po/antiairupperblade（向上的刃气，前 3 帧攻击框），
##      两者的图都在 effect/chargeweapon 下，属于潜龙的蓄满追加（剑气冲击波 + 地震冲击波）。
## 潜龙（驱魔师被动 chargeweapon，见 chargeweapon.gd）：第 1 帧（180ms 抬锤）按住技能键停住蓄气，上限 0.2 秒；
##   松开或蓄满 2 秒后出手：攻击力 ×(1+20%×蓄气比例)、浮空力 +50×蓄气比例；蓄满时第 2 帧生成刃气（50%）与地震冲击波（30%，范围 250px）。
## 没有潜龙的职业（圣骑士 / 蓝拳 / 复仇者复用本脚本）保持原行为：第 2 帧总是生成两个物件（共用 158%+40，共用命中记录，估）。
## 估：上挑浮空基准 LIFT、物件前移、蓄气加成线性。

const LIFT := 220.0      # 估：浮空力比率 100% 时的上挑力
const OBJ_DX := 45.0     # 估
const CHARGE_FRAME := 1

var _cw = null           # 潜龙（没学为 null）
var _charging := false
var _charge_ms := 0.0
var _ratio := 0.0
var _full := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_cw = owner.skill("chargeweapon")
	_charging = false
	_charge_ms = 0.0
	_ratio = 0.0
	_full = false
	play("antiairupper")
	var a := set_attack("antiairupper", prop(1, 158.0), prop(2, 40.0))
	a.lift_up = LIFT * prop(0, 147.0) / 100.0


func on_update(dt: float) -> void:
	if not _charging:
		return
	_charge_ms += dt
	var mx: float = _cw.charge_max_ms("antiair")
	if not _full and _charge_ms >= mx:
		_full = true
		_cw.show_charge(true)
	if (_full and _charge_ms - mx >= _cw.auto_release_ms()) or not skill_key_held():
		_release()


func _release() -> void:
	_charging = false
	_ratio = clampf(_charge_ms / _cw.charge_max_ms("antiair"), 0.0, 1.0)
	owner.ani.paused = false
	_cw.hide_charge()
	if owner.cur_atk != null:
		owner.cur_atk.power_pct *= 1.0 + _cw.prop(5, 20.0) * _ratio / 100.0
		owner.cur_atk.lift_up += _cw.prop(6, 50.0) * _ratio


func on_frame(i: int, _f: Dictionary) -> void:
	if i == CHARGE_FRAME and _cw != null and skill_key_held():
		_charging = true
		_charge_ms = 0.0
		owner.ani.paused = true
		_cw.show_charge(false)
	elif i == 2:
		if _cw == null:
			var q := spawn("po/antiairupperquake", Vector3(OBJ_DX, 0, 0), {"pct": prop(1, 158.0), "fixed": prop(2, 40.0)})
			var b := spawn("po/antiairupperblade", Vector3(OBJ_DX, 0, 0), {"pct": prop(1, 158.0), "fixed": prop(2, 40.0)})
			if b.info != null:
				b.info.lift_up = LIFT * prop(0, 147.0) / 100.0
			share_hits([q, b], 1)
		elif _full:
			var bl := spawn("po/antiairupperblade", Vector3(OBJ_DX, 0, 0), {"pct": _cw.prop(7, 50.0)})
			if bl.info != null:
				bl.info.lift_up = LIFT * prop(0, 147.0) / 100.0 + _cw.prop(6, 50.0)
			_cw.spawn_wave("po/antiairupperquake", OBJ_DX, _cw.prop(9, 30.0), _cw.prop(8, 250.0))


func on_end(_interrupted: bool) -> void:
	if _cw != null:
		_cw.hide_charge()
	_charging = false


## 探针用。
func charge_debug() -> Dictionary:
	return {"ratio": _ratio, "full": _full, "charging": _charging}
