extends "res://dnf/priest_infighter/infighter_skill.gd"
## 3 摆动  指令：↓↓ + C   决斗场 Lv1，CD 1.3s，MP 1
## 数值：prop(0)=lv(0) 移动距离 150px；lv(1)=50（估：按住上 / 下时的纵深位移）。
## 原版说明：抽身的同时快速向后退，按住上下方向键沿对角线移动；只能在意念驱动已施放的状态下使用。
##   摆动动作中按 X：破碎之捶（派生，cancel_into）。
## 动作：animation/sway（3 帧 210ms，全程后退）；光效 character/priest/effect/animation/sway。

const MOVE_MS := 210.0


func setup() -> void:
	cancel_into = ["choppinghammer"]
	cancelable_by_skill = true


func extra_condition() -> bool:
	return willdriver_on()


func on_start() -> void:
	play("sway", "none")
	owner.fx_once({"ani": fx_path("sway")})
	dash_move(-1, prop(0, 150.0), lv(1, 50.0), MOVE_MS)


func on_update(_dt: float) -> void:
	if t_ms >= MOVE_MS:
		owner.vel.x = 0.0
		owner.vel.y = 0.0


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
	owner.vel.y = 0.0


func smoke_prepare(_p2) -> void:
	var w = owner.skill("willdriver")
	if w != null and not w.planted:
		w._plant()
