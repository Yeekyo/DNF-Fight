extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 63 勾拳追击  指令：(前冲攻击中) X   决斗场 Lv20，CD 2s，MP 30
## 数值：prop(0)=lv(0) 物理攻击力 196% + prop(1)=lv(2) 24；prop(2)=lv(1)×0.25 浮空力比率 132.75%。
## ani：secondupper（7 帧 610ms，第 2~5 帧攻击）；atk secondupper（击倒、上挑方向）。
## 触发：跑攻（DASH_ATTACK）中按 X 派生。光效 character/priest/effect/animation/secondupper。
## 估：浮空力比率 100% 对应的上挑力 LIFT。

const LIFT := 240.0   # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.DASH_ATTACK]


func want_trigger(inp: DnfInput) -> bool:
	if owner.state == DnfCharacter.State.DASH_ATTACK and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		return true
	return false


func trigger_priority() -> int:
	return 105


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("secondupper")
	var a := set_attack("secondupper", prop(0, 196.0), prop(1, 24.0))
	a.lift_up = LIFT * prop(2, 132.75) / 100.0
	owner.fx_once({"ani": fx_path("secondupper")})
