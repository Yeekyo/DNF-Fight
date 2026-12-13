extends "res://dnf/priest_infighter/infighter_skill.gd"
## 33 破碎之捶  指令：([摆动]动作中) X   决斗场 Lv20，CD 8s，MP 160
## 数值：prop(0)=lv(0) 物理攻击力 217%；prop(1)=lv(2)×0.25 浮空力比率 99.25%；prop(2)=lv(1) 冲击波物理攻击力 140（固定）。
## 原版说明：摆动后快速向前，以强威力的一拳捶击前方敌人，使命中的敌人撞上地面后弹至空中，并对周围的敌人造成伤害。
## ani：choppinghammer（5 帧 500ms，第 1~2 帧攻击框）；atk choppinghammer（击倒、向下、反弹 bounce；[lift up] 0 由程序给出）。
## obj po/choppinghammersub（冲击波，贴地，第 0~2 帧攻击框，动画播完消失）：第 1 帧在拳头落点生成，固定伤害。
## 光效 character/priest/effect/animation/choppinghammer。拳技精通：暴击率 +20%。
## 估：前冲速度 DASH、浮空力比率 100% 对应的上挑力 LIFT、冲击波位置。

const DASH := 500.0
const LIFT := 300.0


func setup() -> void:
	usable_states = [DnfCharacter.State.SKILL]
	enable_cancel()


func want_trigger(inp: DnfInput) -> bool:
	if in_skill("sway") and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		return true
	return false


func trigger_priority() -> int:
	return 110


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("choppinghammer")
	var a := set_attack("choppinghammer", prop(0, 217.0))
	a.lift_up = LIFT * prop(1, 99.25) / 100.0
	owner.fx_once({"ani": fx_path("choppinghammer")})
	move_forward(DASH)
	cork_crit()


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1:
		owner.vel.x = 0.0
		spawn("po/choppinghammersub", Vector3(70, 0, 0), {"pct": 0.0, "fixed": prop(2, 140.0), "max_hits": 1})


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	cork_crit_off()
