extends "res://dnf/priest_infighter/infighter_skill.gd"
## 2 俯冲  指令：([意念驱动]状态下) Z   决斗场 Lv1，CD 1.3s，MP 1
## 数值：prop(0)=lv(0) 移动距离 150px；lv(1)=50（估：按住上 / 下时的纵深位移 px）；lv(2)=500（含义不明，未用）。
## 原版说明：低身快速向前移动，按上下方向键沿对角线移动；俯冲中再按技能键停止移动。只能在意念驱动已施放的状态下使用。
##   俯冲中 →/↓/↑ + X：俯冲直拳 / 俯冲腹拳 / 俯冲翔拳（派生，cancel_into）。
## 动作：animation/ducking（3 帧 310ms），位移在前 2 帧（140ms，估）内走完；光效 character/priest/effect/animation/ducking。
## Z 单键与空斩打相同：意念驱动存在时优先俯冲（trigger_priority）。

const MOVE_MS := 240.0   # 估


func setup() -> void:
	cancel_into = ["duckingstraight", "duckingbodyblow", "duckingupper"]
	cancelable_by_skill = true


func extra_condition() -> bool:
	return willdriver_on()


func trigger_priority() -> int:
	return 60


func on_start() -> void:
	play("ducking", "none")
	owner.fx_once({"ani": fx_path("ducking")})
	dash_move(1, prop(0, 150.0), lv(1, 50.0), MOVE_MS)


func on_update(_dt: float) -> void:
	if t_ms >= MOVE_MS:
		owner.vel.x = 0.0
		owner.vel.y = 0.0
	elif t_ms > 40.0 and owner.inp.pressed(DnfInput.Key.SKILL, 100.0):
		owner.inp.consume(DnfInput.Key.SKILL)
		owner.vel.x = 0.0
		owner.vel.y = 0.0
		t_ms = MOVE_MS   # 再按技能键：停止移动


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	owner.vel.y = 0.0


func smoke_prepare(_p2) -> void:
	_plant_for_test()


func _plant_for_test() -> void:
	var w = owner.skill("willdriver")
	if w != null and not w.planted:
		w._plant()
