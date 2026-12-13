extends DnfSkill
## 8 三段斩  指令：→(按住) + Z，之后每段再按 Z 追加（可按方向键转身）   决斗场 Lv15  CD 8s（结束后计算）
## 数值（[level property]）：
##   3 连斩：prop(0)+prop(1)=88%+9、prop(2)+prop(3)=88%+9、prop(4)+prop(5)=132%+13
##   5 连斩（剑魂装备太刀，需太刀精通）：prop(6..15) = 88%+9 ×3、132%+13、176%+18
##   lv(0..2) = 88/132/176（%），lv(3..5) = 9/13/18（固定）
## [static data] sd(0)=600 / sd(1)=-1000：推测为滑步初速 / 减速度；初速按 SLIDE_SCALE 换算到本工程像素速度（估：
##   不缩放时每段滑出 ~95px，会穿过被推开的对手；×0.5 后每段约 45px，与 atk 推力 200 推开的距离相当）
## ani：tripleslash1..5（每段 580ms：第 1~3 帧攻击框，第 4 帧 300ms 收招）
## atk：3 连斩 = tripleslash1、tripleslash2、tripleslash3down（最后一段击倒）
##      5 连斩 = tripleslash1、2、3、4、5（第 5 段挑起击倒）
## 追加输入：本段中按 Z 预约下一段，到第 CHAIN_FRAME 帧切换；没有追加输入则收招结束。
## 武器：太刀精通生效时 5 连斩；短剑精通 prop(6) 攻击力 +5%；光剑精通 prop(10) 最后一段浮空力 102。

const SLIDE_SCALE := 0.5        # 估
const CHAIN_FRAME := 3          # 估：已输入追加时，从本段第几帧切到下一段（攻击框最后一帧）


func setup() -> void:
	turn_on_start = true


func segments() -> int:
	return 5 if owner.mastery("blademastery") != null else 3


func on_start() -> void:
	vars["queued"] = false
	_segment(0)


func _segment(i: int) -> void:
	phase = i
	vars["queued"] = false
	var ax: int = owner.inp.axis_x()
	if i > 0 and ax != 0:
		owner.facing = ax
	var five := segments() == 5
	var ani_rel := "tripleslash%d" % (i + 1)
	var atk_rel := "tripleslash%d" % (i + 1)
	var pct := lv(0, 88.0)
	var fixed := lv(3, 9.0)
	if five:
		if i == 3:
			pct = lv(1, 132.0); fixed = lv(4, 13.0)
		elif i == 4:
			pct = lv(2, 176.0); fixed = lv(5, 18.0)
	else:
		if i == 2:
			atk_rel = "tripleslash3down"
			pct = lv(1, 132.0); fixed = lv(4, 13.0)
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	if sm != null:
		pct *= 1.0 + sm.prop(6, 5.0) / 100.0
	play(ani_rel)
	var a := set_attack(atk_rel, pct, fixed)
	var lm: DnfSkill = owner.mastery("lightswordmastery")
	if lm != null and i == segments() - 1 and a != null:
		a.lift_up = maxf(a.lift_up, lm.prop(10, 102.0))
	move_forward(sd(0, 600.0) * SLIDE_SCALE)


func on_update(dt: float) -> void:
	# 滑步：初速 sd(0)，按 sd(1) 减速，收招帧停止
	var v := absf(owner.vel.x) + sd(1, -1000.0) * dt / 1000.0
	if owner.ani.index >= 4:
		v = 0.0
	owner.vel.x = maxf(0.0, v) * owner.facing
	if owner.inp.pressed(DnfInput.Key.SKILL) and phase + 1 < segments():
		owner.inp.consume(DnfInput.Key.SKILL)
		vars["queued"] = true
	if vars.get("queued", false) and owner.ani.index >= CHAIN_FRAME:
		_segment(phase + 1)


func on_ani_end() -> void:
	if vars.get("queued", false) and phase + 1 < segments():
		_segment(phase + 1)
	else:
		finish()


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	start_cooldown()
