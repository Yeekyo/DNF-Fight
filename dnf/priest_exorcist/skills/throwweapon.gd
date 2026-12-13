extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 50 巨旋风  指令：↑→ + Z   决斗场 Lv10，CD 10s，MP 146
## 数值：prop(0)=lv(0) 近身 73%；prop(1)=lv(1) 远端 46%；prop(2)=sd(2)×0.001 多段间隔 0.3 秒；sd(0)=600、sd(1)=1200。
## ani：throwweaponready（210ms）→ throwweaponswing（280ms，全程攻击 = 近身旋转）→ throwweaponthrow（610ms，第 0~2 帧攻击）。
## obj：po/throwweapon（武器旋转飞出，weapon 循环 240ms，全程攻击，atk throwweaponmove），飞完后 disappear。
## 实现：近身阶段用 attackinfo/throwweapon（73%），出手时生成飞行武器（46%，每 0.3 秒一段），飞 sd(0)=600px，存活 sd(1)=1.2 秒。
## 估：飞行速度 = 射程 / 存活时间 × 2（来回各一半）、是否返回（这里只飞出不返回）。

var _w = null


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_w = null
	play("throwweaponready")


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			play("throwweaponswing")
			set_attack("throwweapon", prop(0, 73.0))
		1:
			phase = 2
			play("throwweaponthrow")
			set_attack("throwweapon", prop(0, 73.0))
			var life := sd(1, 1200.0)
			_w = spawn("po/throwweapon", Vector3(50, 0, 60), {"pct": prop(1, 46.0), "life_ms": life,
				"vel": Vector3(sd(0, 600.0) / (life / 1000.0), 0, 0), "hit_interval_ms": prop(2, 0.3) * 1000.0})
			_w.on_end_cb = func(o):
				o.world.play_fx("passiveobject/character/priest/animation/throwweapon/disappear.ani", o.pos, o.facing)
		_:
			finish()
