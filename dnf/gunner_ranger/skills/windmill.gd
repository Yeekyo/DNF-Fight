extends DnfSkill
## 3 回旋踢 Windmill  指令：↓↓ + X   决斗场 Lv33  CD 6s
## 起身回旋踢（8 risingwindmill，被动）：前冲攻击（滑铲）后半段或倒地时按 X 也能直接施放。
## 数值（skl [pvp] level row [103, 1, 22, 128]）：
##   prop(0)=lv(2)=22   发动速度增加率 %（windmillroll 播放速度 ×1.22）
##   prop(1)=lv(1)×2=2  攻击次数（windmillroll 播放 2 遍，每遍一次判定）
##   prop(2)=lv(3)=128  物理攻击力 %    prop(3)=lv(0)=103 固定伤害
## 动作：windmillroll.[pvp].ani（400ms，4 帧全程攻击框，两侧都有）→ windmillstand.ani（300ms 收招）
## 攻击：windmill.atk（[damage] 推 150 浮 50）
## 浮空截击（35 airraid）学会时：回旋中可用方向键移动（airraid prop(0)/prop(1) px/s），
##   命中后按 Z 派生浮空截击（由本脚本直接启动 airraid，扣它自己的 MP/冷却）。
## 估：起身回旋踢在前冲攻击中的可用时机（动作进度 ≥ 40%）。

const RISING_DASH_PROGRESS := 0.4  # 估


func setup() -> void:
	if owner.has_skill("risingwindmill"):
		usable_states = usable_states + [DnfCharacter.State.DOWN]


func trigger_priority() -> int:
	return 60  # 倒地/滑铲中的 X 要先于其它判断


func want_trigger(inp: DnfInput) -> bool:
	if owner.state in [DnfCharacter.State.DOWN, DnfCharacter.State.DASH_ATTACK]:
		if not owner.has_skill("risingwindmill"):
			return super.want_trigger(inp)
		if owner.state == DnfCharacter.State.DASH_ATTACK and owner.ani.progress() < RISING_DASH_PROGRESS:
			return false
		if inp.pressed(DnfInput.Key.ATTACK):
			inp.consume(DnfInput.Key.ATTACK)
			return true
		return false
	return super.want_trigger(inp)


func on_start() -> void:
	vars["rolls"] = 0
	owner.down_protect = false
	owner.vel = Vector3(0, 0, owner.vel.z)
	_roll()


func _roll() -> void:
	vars["rolls"] = int(vars["rolls"]) + 1
	var a: DnfAni = play("windmillroll")
	a.speed *= 1.0 + prop(0) / 100.0
	set_attack("windmill", prop(2), prop(3))


func on_update(_dt: float) -> void:
	if phase != 0 or not owner.has_skill("airraid"):
		return
	var ar: DnfSkill = owner.skill("airraid")
	owner.vel.x = owner.inp.axis_x() * ar.prop(0, 200.0)
	owner.vel.y = owner.inp.axis_y() * ar.prop(1, 100.0)
	if vars.get("hit", false) and ar.cooldown_ms <= 0.0 and owner.mp >= ar.mp_cost() \
			and owner.inp.pressed(DnfInput.Key.SKILL):
		owner.inp.consume(DnfInput.Key.SKILL)
		owner.start_skill(ar)


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	vars["hit"] = true


func on_ani_end() -> void:
	if phase == 0 and int(vars["rolls"]) < int(prop(1, 2.0)):
		_roll()
	elif phase == 0:
		phase = 1
		owner.vel = Vector3(0, 0, owner.vel.z)
		owner.cur_atk = null
		play("windmillstand")
	else:
		finish()


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	owner.vel.y = 0.0
