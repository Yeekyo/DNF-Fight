extends DnfSkill
## 26 复仇反击 Revenger  指令：(被攻击中) + Z   决斗场 Lv28  CD 30s
## 数值（level row [341, 134, 170, 80, 1420]，static data [700]）：
##   prop(0)=sd(0)×0.001=0.7  被攻击后可发动时间（秒）—— 受击硬直开始后 0.7 秒内按 Z
##   prop(1)=lv(0)=341   物理攻击力 %
##   prop(2)=lv(1)=134   发动速度比率 %（countershootready 播放速度 ×1.34）
##   prop(3)=lv(2)×0.1=17  眩晕几率 %    prop(4)=lv(3)=80 眩晕 Lv    prop(5)=lv(4)×0.001=1.42 眩晕持续秒
## 动作：countershootready.ani（500ms）→ countershootshoot.ani（510ms，全程霸体，第 1~3 帧前后两侧攻击框）
## 攻击：countershoot.atk（[damage] 推 200 浮 50）
## 估：准备动作期间霸体；眩晕用延长硬直模拟。


func setup() -> void:
	usable_states = [DnfCharacter.State.HIT]


func trigger_priority() -> int:
	return 150


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.SKILL):
		inp.consume(DnfInput.Key.SKILL)
		return true
	return false


func extra_condition() -> bool:
	return owner.state == DnfCharacter.State.HIT and owner.state_ms <= sd(0, 700.0)


func on_start() -> void:
	owner.hitstun_ms = 0.0
	owner.vel = Vector3.ZERO
	var a: DnfAni = play("countershootready")
	a.speed *= prop(2, 100.0) / 100.0
	owner.super_armor_ms = a.total_ms() / a.speed   # 估


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("countershootshoot")
		set_attack("countershoot", prop(1))
	else:
		finish()


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(t, prop(3), "stun", prop(5) * 1000.0)
