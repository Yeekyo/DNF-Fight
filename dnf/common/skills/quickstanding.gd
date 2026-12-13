extends DnfSkill
## 190 受身蹲伏（全职业通用）  指令：(倒地状态下) C
## skl 原文：“使自身在倒地状态下迅速起身并采取蹲伏姿势；蹲伏状态下，自身会进入无敌状态，效果持续一定时间，
## 通常用于为自己寻找反击机会。”等级数值：prop(0) 蹲伏姿势无敌时间（秒），prop(1) 起身时霸体时间（秒）；
## 决斗场：1 级 1.5 秒 / 0.1 秒，冷却 20 秒，[static data] 500（地下城 300）。
## 还原：按 C 立即从倒地变为蹲伏（sit 动作停在最后一帧）并播放起身闪光 common/commoneffect/animation/quickstandingeffect.ani；
## 蹲伏期间无敌。蹲满无敌时间自动起身；蹲伏超过 [static data] 毫秒后（估：理解为最短蹲伏时间），
## 按方向 / 任意键即起身并接着行动（“寻找反击机会”）。起身时无敌结束，给起身霸体。

const EFFECT := "common/commoneffect/animation/quickstandingeffect.ani"


func setup() -> void:
	usable_states = [DnfCharacter.State.DOWN]


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		return true
	return false


func on_start() -> void:
	owner.down_protect = false
	owner.vel = Vector3.ZERO
	owner.invincible_ms = _crouch_ms()
	owner.play_motion("sit", 0, "none")


func on_ani_end() -> void:
	pass   # sit 只有一帧，停在蹲伏姿势上，由 on_update 决定何时起身


func on_update(_dt: float) -> void:
	if t_ms >= _crouch_ms() or (t_ms >= sd(0, 500.0) and _wants_act()):
		finish()


func on_end(_interrupted: bool) -> void:
	owner.invincible_ms = 0.0   # 无敌只在蹲伏姿势期间
	owner.super_armor_ms = prop(1, 0.1) * 1000.0


func _crouch_ms() -> float:
	return prop(0, 1.5) * 1000.0


## 玩家 / AI 想行动：按住方向，或按了任意按键 / 快捷栏（按键留在缓冲里，起身后下一帧照常处理）。
func _wants_act() -> bool:
	var inp: DnfInput = owner.inp
	if inp.axis_x() != 0 or inp.axis_y() != 0 or not inp.slot_queue.is_empty():
		return true
	for k in DnfInput.BUTTONS:
		if inp.pressed(k):
			return true
	return false
