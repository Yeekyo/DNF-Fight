extends "res://dnf/priest_infighter/infighter_skill.gd"
## 俯冲派生技共用（俯冲直拳 / 俯冲腹拳 / 俯冲翔拳）：俯冲动作中按 方向 + X 触发；子类给出方向与动作。

## 子类覆写：需要按住的方向（DnfInput.Key.FORWARD / DOWN / UP）
func need_dir() -> int:
	return DnfInput.Key.FORWARD


func setup() -> void:
	usable_states = [DnfCharacter.State.SKILL]   # 只能派生（不从站立直接触发；冒烟的指令测试据此跳过）
	enable_cancel()


func want_trigger(inp: DnfInput) -> bool:
	if not in_skill("ducking") or not inp.pressed(DnfInput.Key.ATTACK):
		return false
	var d := need_dir()
	var ok := false
	match d:
		DnfInput.Key.FORWARD:
			ok = inp.is_held(DnfInput.Key.FORWARD, owner.facing) and inp.axis_y() == 0
		DnfInput.Key.DOWN:
			ok = inp.axis_y() > 0
		DnfInput.Key.UP:
			ok = inp.axis_y() < 0
	if ok:
		inp.consume(DnfInput.Key.ATTACK)
	return ok


func trigger_priority() -> int:
	return 110


func on_start() -> void:
	owner.vel = Vector3.ZERO
	begin()


func begin() -> void:
	pass
