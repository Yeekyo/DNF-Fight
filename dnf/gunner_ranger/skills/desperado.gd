extends DnfSkill
## 64 疯狂屠戮 Scud Genocide（觉醒：枪神）  指令：↑↑↓↓ + Z   Lv1  CD 145s  MP 1000
## 原版：聚力一震使周围敌人浮空 → 边向前移动边乱射 2 轮 → 跳到空中旋转着向四周乱射。
## 数值（[pvp] level row [14, 0, 20, 30, 28, -400, 14, 21, 18, 200]）：
##   prop(0)=lv(1)×0.1=0    移动速度增加率 %（决斗场为 0）
##   prop(1)=lv(0)=14       前方乱射每发物理攻击力 %
##   prop(2)=lv(2)=20 ~ prop(3)=lv(3)=30  前方乱射每轮发数（共 2 轮）
##   prop(4)=lv(5)×(-0.1)=40  移动速度比率 %（乱射时的前进速度 = 走速 × 40%）
##   prop(5)=lv(4)=28       空中乱射每发物理攻击力 %
##   prop(6)=lv(6)=14 ~ prop(7)=lv(7)=21  空中乱射发数
##   prop(8)=lv(8)=18       冲击波攻击力（固定伤害）
## 动作：desperadoready1（1180ms，第 6 帧大范围攻击框 = 冲击波，desperadocrash.atk）
##       → desperadoready2（1320ms，第 1 轮前方乱射）→ desperadoready3（1500ms，第 2 轮）
##       → desperadoaerial（循环，跳起空中旋转乱射）→ desperadoland（第 3 帧保持到落地）→ desperadofinish（1100ms）
## 攻击：冲击波 desperadocrash.atk 是 [none] 反应 + 挑起、[stuck] -1000（原版由程序把人挑起来），
##       这里改为 [down]，浮空力 CRASH_LIFT（估）；乱射用即时范围判定 + BulletRevolver.atk（[damage] 浮 150）。
## 估：开场无敌时间、各段判定框、空中起跳速度、乱射在动作内平均分布。
## 特效：三段聚力的冲击光（effect/desperado/ready*crash）挂在身体动作上（data/skill_fx.json）；
##       落地冲击 effect/desperado/burst（8×40ms）在 desperadoland 落地（第 3 帧保持帧结束）时在脚下播。

const START_INVINCIBLE_MS := 700.0   # 估
const CRASH_LIFT := 330.0            # 估
const FRONT_BOX := [-40, -45, 0, 300, 90, 140]     # 估：前方乱射
const AIR_BOX := [-220, -70, -160, 440, 140, 300]  # 估：空中四周乱射（含下方）
const AIR_VZ := 620.0                # 估
const FX_BURST := "character/gunner/effect/animation/desperado/burst.ani"

var _shot: DnfAttackInfo
var _air_shot: DnfAttackInfo


func on_start() -> void:
	owner.invincible_ms = START_INVINCIBLE_MS
	owner.vel = Vector3.ZERO
	play("desperadoready1")
	var c := set_attack("desperadocrash", 0.0, prop(8, 18.0))
	c.reaction = "down"
	c.lift_up = CRASH_LIFT
	c.stuck_ms = 0.0
	_shot = _bullet(prop(1, 14.0))
	_air_shot = _bullet(prop(5, 28.0))


func _bullet(pct: float) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/bulletrevolver")
	a.power(pct)
	a.source = key
	a.hitstop_ms = 0.0
	return a


func _begin_round(rel: String, lo: float, hi: float) -> void:
	var a: DnfAni = play(rel)
	owner.cur_atk = null
	vars["shots"] = rng().randi_range(int(lo), int(hi))
	vars["fired"] = 0
	vars["interval"] = a.total_ms() / a.speed / maxf(1.0, float(vars["shots"]) + 1.0)
	vars["next_ms"] = t_ms + float(vars["interval"])


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			_begin_round("desperadoready2", prop(2, 20.0), prop(3, 30.0))
		1:
			phase = 2
			_begin_round("desperadoready3", prop(2, 20.0), prop(3, 30.0))
		2:
			phase = 3
			owner.vel = Vector3(0, 0, AIR_VZ)
			owner.pos.z = maxf(owner.pos.z, 0.01)
			play("desperadoaerial")
			vars["shots"] = rng().randi_range(int(prop(6, 14.0)), int(prop(7, 21.0)))
			vars["fired"] = 0
			vars["interval"] = (2.0 * AIR_VZ / DnfConst.GRAVITY * 1000.0) / (float(vars["shots"]) + 1.0)
			vars["next_ms"] = t_ms + float(vars["interval"])
		4:
			pass  # 落地保持帧，由 on_landed 推进
		5:
			phase = 6
			play("desperadofinish")
		_:
			finish()


func on_update(_dt: float) -> void:
	if phase in [1, 2]:
		owner.vel.x = owner.facing * DnfConst.WALK_X * prop(4, 40.0) / 100.0 * (1.0 + prop(0) / 100.0)
		_fire(_shot, FRONT_BOX)
	elif phase == 3:
		_fire(_air_shot, AIR_BOX)
		if owner.vel.z < 0.0 and int(vars["fired"]) >= int(vars["shots"]):
			phase = 4
			play("desperadoland")
	if phase == 3 or phase == 4:
		owner.vel.x = 0.0


func _fire(info: DnfAttackInfo, box: Array) -> void:
	if int(vars["fired"]) >= int(vars["shots"]) or t_ms < float(vars["next_ms"]):
		return
	vars["fired"] = int(vars["fired"]) + 1
	vars["next_ms"] = t_ms + float(vars["interval"])
	owner.area_hit(box, info)


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 4 and i == 3 and owner.is_grounded():
		owner.ani.set_frame(4)
		phase = 5
		owner.fx_once({"ani": FX_BURST})


func on_landed() -> void:
	if phase == 3:
		# 还没开完的空中乱射在落地时一次补完
		while int(vars["fired"]) < int(vars["shots"]):
			vars["next_ms"] = 0.0
			_fire(_air_shot, AIR_BOX)
		phase = 4
		play("desperadoland")
	if phase == 4:
		owner.vel = Vector3.ZERO
		owner.ani.set_frame(4)
		phase = 5
		owner.fx_once({"ani": FX_BURST})


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
