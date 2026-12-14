extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 64 恶魔之手  指令：↓→ + Z   决斗场 Lv1，CD 6s，MP 28
## 数值：prop(0)=lv(0) 伸手时固定魔法伤害 27；prop(1)=lv(1) 握住时 54；prop(2)=lv(2)×0.1 束缚几率 10%；
##       prop(3)=lv(3) 束缚 Lv11；prop(4)=lv(4)×0.001 束缚 1 秒；sd(0)=500 有效距离。
## obj：po/grasphandofanger（地面伸出的手，12 帧 960ms，第 1~9 帧攻击，atk grasphandofanger）。
## 实现：施放动作（chr throw 3：deliver1 → deliver2，估）出手时在前方 sd(0) 内最近敌人脚下生成（没有则前方 250px），
##       第一次命中 = 伸手（27），之后同一目标再命中 = 握住（54，按几率束缚 hold）。
## 光效 effect/grasphandofanger：起手 cast1（castdodge 发光层）+ cast2（castnormal 本体层）成对，各 4 帧 320ms；
##       出手（throw_3-2）时 blast1（castdodge 第 2~6 帧）+ blast2（castnormal 第 4~8 帧）接着 cast 播，手上暗焰延续。
## 估：施放动作、两段判定间隔 HIT_GAP、无目标时的落点。

const HIT_GAP := 400.0   # 估
const NO_TARGET_DX := 250.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_3-1", 0, "cast")
	owner.fx_once({"ani": fx_path("grasphandofanger/cast1")})
	owner.fx_once({"ani": fx_path("grasphandofanger/cast2")})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.play_motion("throw_3-2", 0, "cast")
		owner.fx_once({"ani": fx_path("grasphandofanger/blast1")})
		owner.fx_once({"ani": fx_path("grasphandofanger/blast2")})
		_spawn_hand()
	else:
		finish()


func _spawn_hand() -> void:
	var t = front_enemy(sd(0, 500.0))
	var dx: float = absf(t.pos.x - owner.pos.x) if t != null else NO_TARGET_DX
	var dy: float = (t.pos.y - owner.pos.y) if t != null else 0.0
	var p := spawn("po/grasphandofanger", Vector3(dx, dy, 0), {"pct": 0.0, "fixed": prop(0, 27.0),
		"max_hits": 2, "hit_interval_ms": HIT_GAP})
	p.on_hit_cb = func(o, target, _dmg):
		if int(o.hit_count.get(target.get_instance_id(), 0)) == 1 and o.info != null:
			o.info.power(0.0, prop(1, 54.0))   # 下一次 = 握住
		elif int(o.hit_count.get(target.get_instance_id(), 0)) >= 2:
			try_status(target, prop(2, 10.0), "hold", prop(4, 1.0) * 1000.0)
