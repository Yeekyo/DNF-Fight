extends DnfSkill
## 68 破军升龙击  指令：←→→ + Z    决斗场 Lv25  CD 13s（结束后计算，[auto cooltime apply] 0）
## 数值：prop(0) = lv(0) 冲撞攻击力 192%（武器物攻）   prop(1) = lv(1) 上斩攻击力 287%
##       prop(2) = sd(3)×0.001 下捶击蓄气上限 0.6 秒（巨剑/钝器才有的下捶击，太刀不用）
## [static data] sd(0)=700 冲撞初速 px/s、sd(1)=-1500 冲撞减速度 px/s²（按此解释，估）
## ani：chargecrashdash（.[pvp] 版，全程霸体、全程攻击框，350ms）→ chargecrashupper（.[pvp] 版，霸体，第 2~3 帧上斩）
##      → chargecrashfinish（巨剑/钝器的蓄气下捶击：帧 0~2 蓄气姿势 240ms，帧 3~4 武器图层攻击框（atk_w lswd/club），帧 5~7 收招）
##      chargecrashex* 为后期版本的另一套派生，未用。
## atk：chargecrashdash（推 200，命中即转上斩）、chargecrashupper（击倒，浮空 400）、
##      chargecrashfinish（下捶击：击倒，推 300，lift -300 把浮空的对手砸向地面，hit down）
## obj：po/chargecrashsub（钝器冲击波）：钝器精通“追加蓄气型捶击攻击，并生成冲击波”→ 下捶击砸地时放出，
##      物理攻击力 = 钝器精通 prop(7) = 60（原版说明无 %，固定伤害，走内核固定伤害通道），落点身前 WAVE_X（估）。
##      巨剑精通说明也写“并生成冲击波”，但巨剑精通没有冲击波攻击力列，巨剑不放冲击波（未做）。
## 武器：短剑精通 prop(6) 攻击力 +5%。
## 下捶击（巨剑 lswd / 钝器 club）：
##   - 条件：skl“若已学一定等级以上的[巨剑精通]或[钝器精通]并使用巨剑或钝器系武器”；精通说明写“Lv7 以上”，
##     但决斗场精通是固定 Lv1 行（数值里已包含捶击攻击力），本实现按“当前武器对应精通生效（等级 ≥ 1）”放开（估）。
##   - 攻击力：巨剑精通 prop(8)~prop(9) = lv(8)~lv(9) 14~27%、钝器精通 prop(8)~prop(9) = lv(5)~lv(6) 15~30%
##     （“[破军升龙击]捶击物理攻击力 最小~最大”，按蓄气比例插值；短剑加成不适用）。
##   - 输入（估）：上斩期间再按技能键（Z）或上斩结束时仍按住 Z → 进入蓄气；蓄气姿势播完后按住 Z 继续蓄气，
##     松开或蓄满 prop(2) 秒（从下捶击开始计）即砸下。蓄气比例 = 已蓄时间 / prop(2)。
##   - 特效：蓄气 chargecrash/charge（开始时）、砸下 chargecrash/down-slash（帧 3）、砸地尘土 chargecrash/dustdashlast（帧 4，贴地）。
## 行为：霸体向前冲撞，撞到对手或冲撞动作结束后立即接单手上斩把对手挑空。

const FX := "character/swordman/effect/animation/chargecrash/"
const WAVE_X := 90.0          # 估：下捶击武器攻击框（x 30~144）中点
const CHARGE_HOLD_FRAME := 2  # 蓄气姿势最后一帧（按住 Z 时停在这里）


func on_start() -> void:
	phase = 0
	vars["smash"] = false
	play("chargecrashdash")
	set_attack("chargecrashdash", prop(0, 192.0) * _short_bonus())
	move_forward(sd(0, 700.0))


func on_update(dt: float) -> void:
	if phase == 0:
		var v := maxf(0.0, absf(owner.vel.x) + sd(1, -1500.0) * dt / 1000.0)
		owner.vel.x = v * owner.facing
	elif phase == 1:
		# 上斩期间再按技能键 → 追加下捶击（估）
		if not bool(vars.get("smash", false)) and _smash_mastery() != null \
				and owner.inp.pressed(DnfInput.Key.SKILL, t_ms + 1.0):   # 施放后（冲撞/上斩中）新按下的 Z
			owner.inp.consume(DnfInput.Key.SKILL)
			vars["smash"] = true
	elif phase == 2:
		var a: DnfAni = owner.ani
		if a.index >= CHARGE_HOLD_FRAME:
			if owner.inp.is_held(DnfInput.Key.SKILL) and _ratio() < 1.0:
				a.hold()
			else:
				_smash(_ratio())


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0:
		_upper()


func _upper() -> void:
	phase = 1
	vars["upper_t"] = t_ms
	owner.vel = Vector3.ZERO
	play("chargecrashupper")
	set_attack("chargecrashupper", prop(1, 287.0) * _short_bonus())


## 下捶击蓄气：chargecrashfinish 帧 0~2。
func _charge() -> void:
	phase = 2
	vars["charge_t"] = t_ms
	owner.vel = Vector3.ZERO
	play("chargecrashfinish")
	owner.cur_atk = null
	owner.fx_once({"ani": FX + "charge.ani"})


## 蓄气比例 = 从下捶击开始已蓄时间 / prop(2) 秒。
func _ratio() -> float:
	var cap := maxf(1.0, prop(2, 0.6) * 1000.0)
	return clampf((t_ms - float(vars.get("charge_t", t_ms))) / cap, 0.0, 1.0)


## 砸下：跳到帧 3（武器攻击框），攻击力按蓄气比例在精通的最小~最大之间插值。
func _smash(ratio: float) -> void:
	phase = 3
	var m: DnfSkill = _smash_mastery()
	vars["ratio"] = ratio
	owner.ani.set_frame(3)
	owner.reset_hits()
	var pct := lerpf(m.prop(8, 14.0), m.prop(9, 27.0), ratio) if m != null else 0.0
	set_attack("chargecrashfinish", pct)
	owner.fx_once({"ani": FX + "down-slash.ani"})


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 2 and i == 3:
		_smash(_ratio())   # 保险：蓄气帧没被 hold 住时直接砸下
	elif phase == 3 and i == 4:
		owner.fx_once({"ani": FX + "dustdashlast.ani", "ground": true})
		var bm: DnfSkill = owner.mastery("bluntmastery") if owner.has_method("mastery") else null
		if bm != null:
			spawn("po/chargecrashsub", Vector3(WAVE_X, 0, 0), {"pct": 0.0, "fixed": bm.prop(7, 60.0)})


## 当前武器能追加下捶击时返回对应精通（巨剑 / 钝器），否则 null。
func _smash_mastery() -> DnfSkill:
	if not owner.has_method("mastery"):
		return null
	var m: DnfSkill = owner.mastery("heavyswordmastery")
	if m == null:
		m = owner.mastery("bluntmastery")
	return m if m != null and m.level >= 1 else null


## 短剑精通：[破军升龙击]攻击力 +prop(6)%。
func _short_bonus() -> float:
	var sm: DnfSkill = owner.mastery("shortswordmastery") if owner.has_method("mastery") else null
	return 1.0 + sm.prop(6, 5.0) / 100.0 if sm != null else 1.0


func on_ani_end() -> void:
	if phase == 0:
		_upper()
	elif phase == 1:
		if _smash_mastery() != null and (bool(vars.get("smash", false)) or owner.inp.is_held(DnfInput.Key.SKILL)):
			_charge()
		else:
			finish()
	elif phase == 2:
		_smash(_ratio())
	else:
		finish()


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	start_cooldown()
