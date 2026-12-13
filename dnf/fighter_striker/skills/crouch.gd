extends DnfSkill
## 2 蹲伏  指令：↓↓ + C  决斗场 Lv1，CD 6s
## 数值：prop(0)=lv(0)×0.001 蹲下时间上限（2.0 秒）；prop(1)=lv(2) 物理攻击力%（200%）。lv(1)=-500 含义不明。
## ani：animation/crouch（单帧，受击框高度只有 5px —— 原版就是靠这个躲开上段攻击）。
## 原版行为：蹲下保持（ani 只有一帧，由程序保持），按住 ↓ 期间一直蹲着，到时间上限或松开 ↓ 后站起；
## 蹲伏中按 X/Z 以上勾拳动作打出 200% 的反击（派生动作用 animation/liftupper + attackinfo/liftupper，估）。
## 冒烟测试：smoke_prepare 预按一次 X，验证反击派生能命中。

const U := preload("res://dnf/fighter_striker/striker_util.gd")
const MIN_HOLD_MS := 300.0  # 估：不按住 ↓ 时的最短蹲伏时间


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func trigger_priority() -> int:
	return 120  # ↓↓C 要优先于后跳（↓&C）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("crouch", "none")
	owner.ani.paused = true  # 保持帧
	phase = 0


func on_update(_dt: float) -> void:
	if phase == 0:
		var inp: DnfInput = owner.inp
		if inp.pressed(DnfInput.Key.ATTACK) or inp.pressed(DnfInput.Key.SKILL):
			inp.consume(DnfInput.Key.ATTACK)
			inp.consume(DnfInput.Key.SKILL)
			_counter()
		elif t_ms >= prop(0, 2.0) * 1000.0 or (t_ms >= MIN_HOLD_MS and not owner.inp.is_held(DnfInput.Key.DOWN)):
			finish()


func _counter() -> void:
	phase = 1
	play("liftupper")
	var a := set_attack("liftupper", prop(1, 200.0))
	a.lift_up = 200.0  # 估：上勾拳基础浮空力


func on_ani_end() -> void:
	if phase == 1:
		finish()


func smoke_prepare(_target) -> void:
	owner.inp.tap(DnfInput.Key.ATTACK)
