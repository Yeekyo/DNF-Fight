extends "res://dnf/priest_avenger/avenger_skill.gd"
## 116 复仇之刺  指令：↑↑ + Z  决斗场 Lv26，CD 10s
## skl：将身体内的恶魔气息释放出来，形成复仇之刺。数值：prop(0)=lv0 魔法攻击力 762%（暗属性）。
## ani：hedgehog（13 帧 1040ms；第 5~10 帧身体周围的刺攻击框，最大 355×81；.als 的刺 / 黑点 / 发光层）；
##      atk hedgehog（暗属性魔法，推 100 浮空 200）。攻击框连续 6 帧，每个目标只吃一次。

func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("hedgehog")
	set_attack("hedgehog", prop(0, 762.0))


func on_ani_end() -> void:
	finish()
