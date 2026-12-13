extends "res://dnf/priest_infighter/skills/ducking_derive.gd"
## 57 俯冲腹拳  指令：([俯冲]动作中) ↓ + X   决斗场 Lv31，CD 4.5s，MP 95
## 数值：prop(0)=lv(0) 物理攻击力 222%；prop(1)=lv(2)×0.1 眩晕几率 15.3%；prop(2)=lv(4)×0.001 眩晕 1.517 秒；prop(3)=lv(3) 眩晕 Lv80；
##       lv(1)=2028（估：说明“使敌人进入长时间的僵直状态”——僵直时间 2028ms）。
## ani：duckingbodyblow（4 帧 500ms，第 2 帧 320ms 攻击框）；atk duckingbodyblow（硬直）。光效 character/priest/effect/animation/duckingbodyblow。
## 拳技精通：暴击率 +20%。

func need_dir() -> int:
	return DnfInput.Key.DOWN


func begin() -> void:
	play("duckingbodyblow")
	var a := set_attack("duckingbodyblow", prop(0, 222.0))
	a.force_hit_stun_ms = lv(1, 2028.0)
	owner.fx_once({"ani": fx_path("duckingbodyblow")})
	cork_crit()


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	try_status(target, prop(1, 15.3), "stun", prop(2, 1.517) * 1000.0, {"level": prop(3, 80.0)})


func on_end(_interrupted: bool) -> void:
	cork_crit_off()
