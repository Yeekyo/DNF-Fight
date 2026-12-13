extends DnfSkill
## 35 浮空截击 Air Raid  指令：([回旋踢]动作中) 方向键 / 命中后 Z   决斗场 Lv20  CD 12s
## 原版：回旋踢中可以用方向键移动；回旋踢命中敌人时再按技能键，向上猛踢把敌人踢飞（最多 sd(0)=2 次）。
## 数值（level row [200, 100, 59, 180, 90]，static data [2, 80, 400, 30, 200, 50, 50]）：
##   prop(0)=lv(0)=200 回旋中 X 轴移动 px/s   prop(1)=lv(1)=100 Y 轴移动 px/s（由 windmill.gd 使用）
##   prop(2)=lv(2)=59 “物理攻击力”（[level property] 类型 -2 = 固定伤害）
##   prop(3)=sd(0)=2 攻击次数上限
##   lv(3)=180 说明文字未引用，不使用（固定伤害 59 走内核固定伤害通道放大，见 dnf_const.gd FIXED_ATK_DIV）
##   sd(2)=400 估：上踢时自身起跳速度 px/s；sd(4)=200 估：目标浮空力
## 动作：airraid.[pvp].ani（400ms，4 帧全程攻击框）；攻击：airraid.atk（[down]、挑起，没有浮空力数值 → 用 sd(4)）
## 只能从回旋踢派生（windmill.gd 调用 owner.start_skill），不响应普通搓招。


func setup() -> void:
	usable_states = []


func want_trigger(_inp: DnfInput) -> bool:
	return false


func on_start() -> void:
	vars["kicks"] = 0
	_kick()


func _kick() -> void:
	vars["kicks"] = int(vars["kicks"]) + 1
	vars["hit"] = false
	play("airraid")
	var a := set_attack("airraid", 0.0, prop(2, 59.0))
	a.lift_up = sd(4, 200.0) * 1.5   # 估
	a.push_aside = 30.0              # 估
	owner.vel = Vector3(owner.facing * 60.0, 0, sd(2, 400.0) * 1.2)  # 估
	owner.pos.z = maxf(owner.pos.z, 0.01)


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	vars["hit"] = true


func on_update(_dt: float) -> void:
	if vars.get("hit", false) and int(vars["kicks"]) < int(sd(0, 2.0)) \
			and owner.inp.pressed(DnfInput.Key.SKILL):
		owner.inp.consume(DnfInput.Key.SKILL)
		_kick()


func on_ani_end() -> void:
	owner.cur_atk = null
	if not owner.is_airborne():
		finish()


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	finish()
