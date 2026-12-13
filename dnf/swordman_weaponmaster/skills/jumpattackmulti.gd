extends DnfSkill
## 17 空中连斩  指令：跳跃攻击后（空中）继续按 X    Lv1（无 [pvp] 段，用通用段）  MP 10
## 数值：prop(0) = lv(0) 物理攻击力 180%；太刀精通 prop(3) = 30%（[空中连斩]附加物理攻击力，加算，估）
## ani：jumpattackmultislash1 / jumpattackmultislash2 交替（各 370ms，第 2~3 帧攻击框）
## atk：无专用 atk，借用 attackinfo/jumpattack（击倒，推 270 浮空 180）（估）
## 行为：空中第一次 X 是普通跳攻；跳攻出招后或跳攻结束后的下落中再按 X → 连斩，每次出刀轻微托空，
##       连斩中继续按 X 交替两种斩击，每次跳跃最多 MAX_SLASH 次，落地结束。
## 估：MAX_SLASH、HOVER_VZ、触发时机（跳攻进行到 CHAIN_RATIO 后）。

const MAX_SLASH := 4          # 估
const HOVER_VZ := 80.0        # 估：每次斩击给的向上速度（托空）
const CHAIN_RATIO := 0.5      # 估

var used := 0


func setup() -> void:
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func trigger_priority() -> int:
	return 105


func extra_condition() -> bool:
	return used < MAX_SLASH


func want_trigger(inp: DnfInput) -> bool:
	if not owner.jump_attack_used or not inp.pressed(DnfInput.Key.ATTACK):
		return false
	if owner.state == DnfCharacter.State.JUMP_ATTACK and owner.ani.progress() < CHAIN_RATIO:
		return false
	inp.consume(DnfInput.Key.ATTACK)
	return true


func on_owner_state(state: int, _dt: float) -> void:
	if state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]:
		used = 0


func _pct() -> float:
	var bm: DnfSkill = owner.skill("blademastery")
	return prop(0, 180.0) + (bm.prop(3, 30.0) if bm != null else 0.0)


func on_start() -> void:
	_slash()


func _slash() -> void:
	used += 1
	vars["queued"] = false
	play("jumpattackmultislash%d" % (1 if used % 2 == 1 else 2))
	set_attack("jumpattack", _pct())
	if owner.is_airborne():
		owner.vel.z = maxf(owner.vel.z, HOVER_VZ)


func on_update(_dt: float) -> void:
	if owner.inp.pressed(DnfInput.Key.ATTACK) and used < MAX_SLASH:
		owner.inp.consume(DnfInput.Key.ATTACK)
		vars["queued"] = true


func on_ani_end() -> void:
	if vars.get("queued", false) and used < MAX_SLASH and owner.is_airborne():
		_slash()
	else:
		finish()


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	finish()
