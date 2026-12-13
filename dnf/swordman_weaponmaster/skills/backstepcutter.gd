extends DnfSkill
## 49 后跳斩  指令：([后跳]动作中) X    Lv1（无 [pvp] 段）  CD 2s  MP 3
## 数值：无 [level info]；sd(0)=100 → 按 100% 物理攻击力（估）
## ani：无专用动作，用跳跃攻击 jumpattack（估）  atk：借用 attackinfo/jumpattack（击倒，推 270 浮空 180）（估）
## 行为：后跳（通用技能 backstep）空中按 X，一边后退一边向前挥刀，落地结束。
##       后跳中只允许派生本技能：backstep.cancel_into = ["backstepcutter"]。
## 武器：钝器精通 prop(3) 浮空力 350（作为本招 lift_up），落地时生成钝器冲击波 prop(4) = 15（原版说明无 %，固定伤害，走内核固定伤害通道：固定值 × 攻击力 / FIXED_ATK_DIV）。
## 估：后退速度保留比例 KEEP_VX。

const KEEP_VX := 0.5   # 估


func setup() -> void:
	usable_states = []   # 只能从后跳派生
	var bs: DnfSkill = owner.skill("backstep")
	if bs != null:
		bs.cancelable_by_skill = true
		bs.cancel_into = ["backstepcutter"]


func trigger_priority() -> int:
	return 130


func extra_condition() -> bool:
	return owner.cur_skill != null and owner.cur_skill.key == "backstep"


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		return true
	return false


func can_use() -> bool:
	if cooldown_ms > 0.0 or owner.mp < mp_cost():
		return false
	return extra_condition()


func smoke_prepare(_target) -> void:
	owner.cast("backstep", true)


func on_start() -> void:
	owner.vel.x *= KEEP_VX
	play("jumpattack")
	var a := set_attack("jumpattack", sd(0, 100.0))
	var bm: DnfSkill = owner.mastery("bluntmastery")
	if bm != null and a != null:
		a.lift_up = bm.prop(3, 350.0)


func on_update(_dt: float) -> void:
	if owner.ani.finished and owner.is_airborne():
		owner.play_hold_frame("animation/jumpattack", 5)
		owner.cur_atk = null


func on_ani_end() -> void:
	if not owner.is_airborne():
		finish()


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	var bm: DnfSkill = owner.mastery("bluntmastery")
	if bm != null:
		owner.blunt_wave(Vector3(40, 0, 0), bm.prop(4, 15.0))   # 估：冲击波在身前 40px
	finish()
