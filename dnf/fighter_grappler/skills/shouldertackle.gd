extends DnfSkill
## 54 野蛮冲撞  指令：←↓→ + Z  决斗场 Lv20，CD 8s，MP 151.88
## 数值：prop(0)=sd0×0.001 蓄气时间上限 0.3 秒  prop(1..2)=lv0~lv1 对冲撞的敌人攻击力 366%~550%（武器物攻，随蓄气）
##   prop(3..4)=lv2~lv3 间接性攻击力 220~330（被撞飞的敌人撞到其他敌人，1v1 用不到）；
##   [static data] [300, -500, 550, 700, -1000, 0, 5000]：sd2 / sd3 推测冲撞速度的下 / 上限 550 / 700（估）。
## 原版：按住技能键蓄气（animation/shouldertackle 第 1 帧保持 10000ms），松开或蓄满后肩撞冲出
##   （第 2~3 帧攻击框，attackinfo/shouldertackle：击倒，推 690 浮空 300），蓄得越久越痛。
## 实现：第 1 帧时按住 Z（技能键）蓄气，最多 prop(0) 秒；松开或蓄满跳到第 2 帧，威力和冲撞速度按蓄气比例插值，
##   第 2~3 帧向前冲（速度 sd2~sd3 px/s）。
## 估：冲撞速度含义、未按住时立即出招。

## 特效：肩撞火焰 shouldertackle.ani 由 skill_fx 挂在身体第 2 帧；命中时在目标处播 shouldertacklehit。
const HIT_FX := "character/fighter/effect/animation/shouldertacklehit.ani"
const HIT_DZ := 45.0   # 估：命中图以原点为中心，放在目标身体中部

var _charge := 0.0
var _released := false


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_charge = 0.0
	_released = false
	phase = 0
	owner.vel = Vector3.ZERO
	play("shouldertackle")


func on_update(dt: float) -> void:
	var a: DnfAni = owner.ani
	if phase == 0 and a.index == 1:
		var cap := prop(0, 0.3) * 1000.0
		if owner.inp.is_held(DnfInput.Key.SKILL) and _charge < cap:
			_charge += dt
		else:
			_go()
	elif phase == 1:
		if a.index in [2, 3]:
			var k := clampf(_charge / maxf(1.0, prop(0, 0.3) * 1000.0), 0.0, 1.0)
			move_forward(lerpf(sd(2, 550.0), sd(3, 700.0), k))
		else:
			owner.vel.x = 0.0


func _go() -> void:
	phase = 1
	var k := clampf(_charge / maxf(1.0, prop(0, 0.3) * 1000.0), 0.0, 1.0)
	set_attack("attackinfo/shouldertackle", lerpf(prop(1, 366.0), prop(2, 550.0), k), 0.0)
	owner.ani.set_frame(2)


func on_ani_end() -> void:
	finish()


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0


func on_hit(target, _info, _dmg) -> void:
	if owner.world != null and target != null:
		var at: Vector3 = target.pos + Vector3(0, 0, HIT_DZ)
		owner.world.play_fx(HIT_FX, at, owner.facing, {})
