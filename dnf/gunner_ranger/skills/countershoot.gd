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
## 特效：effect/countershoot/hand（双手闪光 3×60ms）在准备动作开始时播；countershoot/shoot（枪口火光 4×80ms）
##       在 countershootshoot 第 1 帧（两侧攻击框出现）前后两侧枪口各播一次。两个特效 ani 都以脚底为原点，
##       原版由程序放到手 / 枪口处，这里按身体图估位置（HAND_FX / MUZZLE_FRONT / MUZZLE_BACK，估）。

const FX_HAND := "character/gunner/effect/animation/countershoot/hand.ani"
const FX_SHOOT := "character/gunner/effect/animation/countershoot/shoot.ani"
const HAND_FX := Vector2(20, 105)        # 估：准备姿势双手在胸前
const MUZZLE_FRONT := Vector2(85, 105)   # 估：前手枪口
const MUZZLE_BACK := Vector2(-55, 100)   # 估：后手枪口（特效左右镜像）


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
	owner.fx_once({"ani": FX_HAND, "dx": HAND_FX.x, "dy": HAND_FX.y})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("countershootshoot")
		set_attack("countershoot", prop(1))
	else:
		finish()


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 1:
		owner.fx_once({"ani": FX_SHOOT, "dx": MUZZLE_FRONT.x, "dy": MUZZLE_FRONT.y})
		owner.fx_once({"ani": FX_SHOOT, "dx": MUZZLE_BACK.x, "dy": MUZZLE_BACK.y, "mirror": true})


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(t, prop(3), "stun", prop(5) * 1000.0)
