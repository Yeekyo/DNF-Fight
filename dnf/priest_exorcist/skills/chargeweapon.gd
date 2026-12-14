extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 66 潜龙（被动）  决斗场 Lv1
## 说明：[普通攻击的最后一击]、[空斩打]、[巨旋风] 可以蓄气攻击（在对应动作的蓄气帧按住攻击键 / 技能键）；蓄满后一定时间自动出手。
##   普攻最后一击：增加攻击力；蓄满附加霸体与冲击波（po/chargeweaponsub「潜龙的冲击波」，jam-ground 图）。
##   空斩打：增加攻击力与浮空力；蓄满附加剑气冲击波（po/antiairupperblade）与地震冲击波（po/antiairupperquake）。
##   巨旋风：增加攻击力、飞行距离、最后原地旋转的时间；蓄满附加霸体并多旋转 1 次后再抛出。
## 数值（[level property] 16 列，pvp Lv1 = [200,10,200,30,200,20,50,50,250,30,300,10,10,20,400,2000]）：
##   文案只有 15 行且前 4 行标成“巨旋风”，按说明的三段顺序对应（列含义按顺序推断）：
##   prop(0)=lv(0)×0.001 普攻最后一击蓄气时间 0.2 秒（文案“巨兵下击缓冲时间”）；prop(1)=lv(1) 普攻追加攻击力 10%；
##   prop(2)=lv(2) 普攻冲击波范围 200px；prop(3)=lv(3) 普攻冲击波攻击力 30%；
##   prop(4)=lv(4)×0.001 空斩打蓄气时间 0.2 秒；prop(5)=lv(5) 空斩打追加攻击力 20%；prop(6)=lv(6) 浮空力追加 50；
##   prop(7)=lv(7) 空斩打刀刃攻击力 50%；prop(8)=lv(8) 空斩打冲击波范围 250px；prop(9)=lv(9) 空斩打冲击波攻击力 30%；
##   prop(10)=lv(10)×0.001 巨旋风蓄气时间 0.3 秒；prop(11)=lv(11) 近身追加攻击力 10%；prop(12)=lv(12) 远距离追加攻击力 10%；
##   prop(13)=lv(13) 击飞（飞行）距离增加率 20%；prop(14)=lv(14)×0.001 寿命（原地旋转）增加 0.4 秒；
##   prop(15)=lv(15)×0.001 = 2.0 秒：文案未写，估为“蓄满后自动出手”的等待时间。
## 估：蓄气未满时各项加成按蓄气比例线性给；攻击力加成按乘算；浮空力追加按 lift_up 绝对值；冲击波范围按
##     物件攻击框全宽（298px ≈ 300px）缩放；冲击波生成帧 / 前移；蓄气光效（蓄气中 repeatedsmash/charge 的 jam-charge 收束、
##     蓄满后循环 chargeweapon.ani 的 jam-charge(n) 爆闪）。
## 普攻部分由职业脚本 priest_exorcist.gd 的 _update_state 每帧调 tick_basic()；空斩打 / 巨旋风脚本调本脚本的辅助函数。

const FX_KEY := "chargeweapon"
const BASIC_CHARGE_FRAME := 2   # attack4 第 2 帧（200ms 抬锤）= 蓄气帧
const BASIC_WAVE_FRAME := 5     # attack4 第 5 帧锤落地（攻击框贴地前方）生成冲击波，估
const BASIC_WAVE_DX := 130.0    # 估：第 5 帧攻击框中心
const WAVE_BASE_W := 300.0      # chargeweaponsub / antiairupperquake 攻击框全宽 298px

var _b_ani = null       # 正在跟踪的普攻最后一击 ani
var _b_state := 0       # 0 等蓄气帧 / 1 蓄气中 / 2 已出手 / 3 未蓄气
var _b_ms := 0.0
var _b_ratio := 0.0
var _b_full := false
var _b_wave := false


# ------------------------------------------------------------------ 通用
## 蓄气上限（ms）：kind = "basic" / "antiair" / "throw"
func charge_max_ms(kind: String) -> float:
	match kind:
		"basic":
			return maxf(1.0, prop(0, 0.2) * 1000.0)
		"antiair":
			return maxf(1.0, prop(4, 0.2) * 1000.0)
		_:
			return maxf(1.0, prop(10, 0.3) * 1000.0)


## 蓄满后自动出手的等待（ms，估）。
func auto_release_ms() -> float:
	return prop(15, 2.0) * 1000.0


## 蓄气中 / 蓄满的光效。
func show_charge(full: bool) -> void:
	if full:
		owner.set_buff_fx(FX_KEY, {"loop": [{"ani": fx_path("chargeweapon")}]})
	else:
		owner.set_buff_fx(FX_KEY, {"loop": [{"ani": fx_path("repeatedsmash/charge")}]})


func hide_charge() -> void:
	owner.clear_buff_fx(FX_KEY)


## 冲击波物件（rng_px = 范围）。
func spawn_wave(obj_rel: String, dx: float, pct: float, rng_px: float) -> DnfPassiveObject:
	var o := spawn(obj_rel, Vector3(dx, 0, 0), {"pct": pct})
	var s := rng_px / WAVE_BASE_W
	o.scale_boxes(s, s, 1.0)
	return o


# ------------------------------------------------------------------ 普攻最后一击
func tick_basic(dt: float) -> void:
	var o = owner
	var last: int = o.motion_count("attack") - 1
	if o.state != DnfCharacter.State.ATTACK or o.combo_index != last or last < 0 or o.ani == null:
		_reset_basic()
		return
	if o.ani != _b_ani:
		_reset_basic()
		_b_ani = o.ani
	match _b_state:
		0:
			if o.ani.index == BASIC_CHARGE_FRAME and o.inp.is_held(DnfInput.Key.ATTACK):
				_b_state = 1
				_b_ms = 0.0
				o.ani.paused = true
				show_charge(false)
			elif o.ani.index > BASIC_CHARGE_FRAME:
				_b_state = 3
		1:
			_b_ms += dt
			var mx := charge_max_ms("basic")
			if not _b_full and _b_ms >= mx:
				_b_full = true
				show_charge(true)
			if _b_full:
				o.super_armor_ms = maxf(o.super_armor_ms, 100.0)
			var auto := _b_full and _b_ms - mx >= auto_release_ms()
			if auto or not o.inp.is_held(DnfInput.Key.ATTACK):
				_release_basic()
		2:
			if _b_full:
				o.super_armor_ms = maxf(o.super_armor_ms, 100.0)   # 蓄满：出手到动作结束都有霸体
				if not _b_wave and o.ani.index >= BASIC_WAVE_FRAME:
					_b_wave = true
					spawn_wave("po/chargeweaponsub", BASIC_WAVE_DX, prop(3, 30.0), prop(2, 200.0))


func _release_basic() -> void:
	_b_state = 2
	_b_ratio = clampf(_b_ms / charge_max_ms("basic"), 0.0, 1.0)
	owner.ani.paused = false
	hide_charge()
	if owner.cur_atk != null:
		owner.cur_atk.power_pct *= 1.0 + prop(1, 10.0) * _b_ratio / 100.0
		owner.cur_atk.extra["chargeweapon"] = _b_ratio


func _reset_basic() -> void:
	if _b_state == 1:
		hide_charge()
		if _b_ani != null:
			_b_ani.paused = false
	_b_ani = null
	_b_state = 0
	_b_ms = 0.0
	_b_ratio = 0.0
	_b_full = false
	_b_wave = false


## 探针 / 调试用：普攻最后一击当前状态。
func basic_debug() -> Dictionary:
	return {"state": _b_state, "ms": _b_ms, "ratio": _b_ratio, "full": _b_full, "wave": _b_wave}
