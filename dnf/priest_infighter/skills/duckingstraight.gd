extends "res://dnf/priest_infighter/skills/ducking_derive.gd"
## 56 俯冲直拳  指令：([俯冲]动作中) → + X   决斗场 Lv25，CD 4.5s，MP 80
## 数值：prop(0)=lv(0) 物理攻击力 366%。原版说明：俯冲中向前方敌人发出直拳，可以击飞敌人。
## ani：duckingstraight（7 帧 480ms，第 1~5 帧攻击框）；atk duckingstraight（击倒，决斗场横推 600）。光效 character/priest/effect/animation/duckingstraight。
## 拳技精通：Lv ≥ sd(10)=1 时命中后追击 prop(2)=30%。

func need_dir() -> int:
	return DnfInput.Key.FORWARD


func begin() -> void:
	play("duckingstraight")
	set_attack("duckingstraight", prop(0, 366.0))
	owner.fx_once({"ani": fx_path("duckingstraight")})


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	if not vars.get("follow", false):
		vars["follow"] = true
		cork_follow(target, 2, 10)
