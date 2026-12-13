extends DnfSkill
## 66 流星闪影击  指令：→↓→ + Z  决斗场 Lv15，CD 20s，MP 305.8
## skl：“向前方敌人发出连续直刺，最后攻击时出现气场并击飞敌人。发动后自身会进入霸体状态，按跳跃键可以中断技能。
##       连续按攻击键时，可以给予敌人更多直刺攻击并增加最后的终结攻击伤害。”
## 数值：prop(0..1)=sd3..sd4 直刺次数 6~10；prop(2)=lv0 直刺 45%；prop(3..4)=lv1..lv2 终结 134~223%。
## 动作：randompiercestriketry（400ms）→ randompiercestrikeloop（280ms，全帧攻击框，每播一遍算一次直刺）× N
##       → randompiercestrikefinish（终结，第 3~6 帧攻击框）。连按过 X 时改用 loopex / finishex（光效更强的版本，估）。
##       直刺次数 = prop(0) + 期间按 X 的次数（上限 prop(1)）；终结威力按多出的次数在 prop(3)~prop(4) 之间插值。
##       全程霸体；按 C（跳跃）中断。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["presses"] = 0
	vars["loops"] = 0
	play("animation/randompiercestriketry")


func on_update(_dt: float) -> void:
	owner.super_armor_ms = maxf(owner.super_armor_ms, 100.0)
	var inp: DnfInput = owner.inp
	if inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		finish()
		return
	if phase == 1 and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		vars["presses"] = int(vars["presses"]) + 1


func _extra() -> int:
	return clampi(int(vars["presses"]), 0, int(prop(1, 10.0) - prop(0, 6.0)))


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			_loop()
		1:
			vars["loops"] = int(vars["loops"]) + 1
			if int(vars["loops"]) < int(prop(0, 6.0)) + _extra():
				_loop()
			else:
				phase = 2
				var ex := _extra() > 0
				owner.skill_goto("animation/randompiercestrikefinishex" if ex else "animation/randompiercestrikefinish",
					"attackinfo/randompiercestrikefinishex" if ex else "attackinfo/randompiercestrikefinish")
				var span := maxf(1.0, prop(1, 10.0) - prop(0, 6.0))
				owner.cur_atk.power(lerpf(prop(3, 134.0), prop(4, 223.0), float(_extra()) / span))
				owner.cur_atk.source = key
		_:
			finish()


func _loop() -> void:
	var ex := _extra() > 0
	owner.skill_goto("animation/randompiercestrikeloopex" if ex else "animation/randompiercestrikeloop",
		"attackinfo/randompiercestrikeloopex" if ex else "attackinfo/randompiercestrikeloop")
	owner.cur_atk.power(prop(2, 45.0))
	owner.cur_atk.source = key
