extends "res://dnf/priest_infighter/infighter_skill.gd"
## 76 圣拳捶击  指令：→↑ + Z   决斗场 Lv10，CD 8s，MP 28
## 数值：prop(0)=lv(0) 物理攻击力 74%；prop(1)=lv(1) 冲击波物理攻击力 74（固定）；prop(2)=sd(0) 攻击倒地敌人时攻击力 +40%。
## 原版说明：用拳头猛烈捶击地面，使敌人受到伤害并引发冲击波。
## ani：divinecrush（5 帧 480ms，第 1~3 帧攻击框）；atk divinecrush（击倒、向下）。
## obj po/divinecrush（冲击波 crush，第 0~3 帧攻击框，动画播完消失）：第 2 帧（拳头落地）在身前生成。
## 实现：出拳 / 生成冲击波时，前方最近的敌人处于倒地（含起身）则本次威力 ×(1+40%)（1v1 下等同“打倒地敌人时增加”）。
## 估：冲击波生成位置。

const WAVE_DX := 40.0


func setup() -> void:
	turn_on_start = true
	enable_cancel()


func _down_bonus() -> float:
	var t = front_enemy(250.0)
	if t != null and t.state in [DnfCharacter.State.DOWN, DnfCharacter.State.GETUP]:
		return 1.0 + prop(2, 40.0) / 100.0
	return 1.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("divinecrush")
	set_attack("divinecrush", prop(0, 74.0) * _down_bonus())


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2 and phase == 0:
		phase = 1
		spawn("po/divinecrush", Vector3(WAVE_DX, 0, 0), {"pct": 0.0, "fixed": prop(1, 74.0) * _down_bonus(), "max_hits": 1})
