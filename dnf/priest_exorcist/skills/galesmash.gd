extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 85 疾风打  指令：→↑ + Z   决斗场 Lv15，CD 8s，MP 95
## 数值：prop(0)=lv(0) 撞击 53%；prop(1)=lv(1) 挥舞 210%；prop(2)=lv(2)×0.1 眩晕几率 2.2%；prop(3)=lv(3) 眩晕 Lv49；
##       prop(4)=lv(4)×0.001 眩晕 1.483 秒；sd(0)=900（突进速度 px/s，估）。
## ani：galesmash1（单帧 250ms 撞击，带攻击框）→ galesmash2（决斗场版 5 帧 550ms，第 1~2 帧挥舞）。
## atk：galesmash1（横推 300 浮空 120）、galesmash2（横推 300 浮空 100）。光效 effect/galesmash/dash、smash。
## 估：突进速度取 sd(0)；撞击横推改为 RAM_PUSH（原版 300 会让挥舞落空，推测原版撞击期间目标被推着走）。

const RAM_PUSH := 60.0   # 估


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars.erase("rammed")
	play("galesmash1")
	var a := set_attack("galesmash1", prop(0, 53.0))
	a.push_aside = RAM_PUSH   # 原版 atk 横推 300：撞完人就飞出挥舞范围；突进中目标随身体前移，这里改小让挥舞接上（估）
	a.lift_up = 0.0
	owner.fx_once({"ani": fx_path("galesmash/dash")})


func on_update(_dt: float) -> void:
	if phase == 0:
		move_forward(0.0 if vars.get("rammed", false) else sd(0, 900.0))


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.vel.x = 0.0
		play("galesmash2")
		set_attack("galesmash2", prop(1, 210.0))
		owner.fx_once({"ani": fx_path("galesmash/smash")})
	else:
		finish()


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0:
		vars["rammed"] = true   # 撞到人就停住突进（不穿过去），挥舞接上
		owner.vel.x = 0.0
	if phase == 1:
		try_status(target, prop(2, 2.2), "stun", prop(4, 1.483) * 1000.0)


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
