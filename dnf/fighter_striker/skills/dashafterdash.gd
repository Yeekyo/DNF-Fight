extends DnfSkill
## 84 疾风追击  指令：(前冲攻击中) X  决斗场 Lv6，CD 2s
## 数值：prop(0..3)=lv(0..3) 第 1~4 击物理攻击力%（60 / 88 / 73 / 119%）
## [static data] [1200,-10000,1200,-10000,600,-10000,0]：含义不明（推测各段推力/硬直，-10000 为“不限”标记），未用。
## skl 说明：“前冲攻击后快速连续攻击；前冲攻击命中敌人时敌人不会倒地（见职业脚本 start_dash_attack）；
##   疾风追击的每一击会消耗一定 MP。”
## ani/atk：animation/dashafterdashcombo1..4 + attackinfo/dashafterdashcombo1..4（1~3 击站立硬直，第 4 击击倒）。
## 操作：跑攻中按 X 出第 1 击；每一段动作中再按 X 预约下一段（每段扣一次 MP），不按则收招。
## 第 1~3 击改为站立硬直（见 _combo 注释），第 4 击保持原 atk（击倒 + 浮空 200）。
## 冒烟测试：强制释放时预按 X，测试第 1→2 段的派生。

var _queued := false


func setup() -> void:
	usable_states = [DnfCharacter.State.DASH_ATTACK]


func trigger_priority() -> int:
	return 150


func want_trigger(inp: DnfInput) -> bool:
	if owner.ani != null and owner.ani.index >= 1 and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		return true
	return false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_queued = false
	_combo(1)


func _combo(n: int) -> void:
	phase = n
	_queued = false
	play("dashafterdashcombo%d" % n)
	var a := set_attack("dashafterdashcombo%d" % n, prop(n - 1, 60.0))
	if n < 4:
		# 第 1~3 击 atk 是 reaction=damage + direction=lift_up：原版是“站立受击（上挑动作）”，
		# 内核会把 lift_up 方向当成挑空（launches_ground_target），这里改成 horizon 保持站立，连段才接得上。
		a.direction = "horizon"


func on_update(_dt: float) -> void:
	var inp: DnfInput = owner.inp
	if phase < 4 and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		_queued = true


func on_ani_end() -> void:
	if _queued and phase < 4 and owner.mp >= mp_cost():
		owner.mp -= mp_cost()
		_combo(phase + 1)
	else:
		finish()


func smoke_prepare(_target) -> void:
	owner.inp.tap(DnfInput.Key.ATTACK)
