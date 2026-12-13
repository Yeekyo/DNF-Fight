extends "res://dnf/priest_infighter/skills/ducking_derive.gd"
## 58 俯冲翔拳  指令：([俯冲]动作中) ↑ + X   决斗场 Lv25，CD 4.5s，MP 80
## 数值：prop(0)=lv(0) 物理攻击力 460%；prop(1)=lv(1)×0.25 浮空力比率 106%。原版说明：俯冲中向前方敌人发出上勾拳，使敌人浮空。
## ani：duckingupper（6 帧 560ms，第 2~4 帧攻击框）；atk duckingupper（击倒、上挑；[lift up] 0，由程序按浮空力比率给出）。
## 光效 character/priest/effect/animation/duckingupper。拳技精通：Lv ≥ sd(11)=4 时命中后追击 prop(3)=30%。
## 估：浮空力比率 100% 对应的上挑力 LIFT。

const LIFT := 330.0   # 估


func need_dir() -> int:
	return DnfInput.Key.UP


func begin() -> void:
	play("duckingupper")
	var a := set_attack("duckingupper", prop(0, 460.0))
	a.lift_up = LIFT * prop(1, 106.0) / 100.0
	owner.fx_once({"ani": fx_path("duckingupper")})


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	if not vars.get("follow", false):
		vars["follow"] = true
		cork_follow(target, 3, 11)
