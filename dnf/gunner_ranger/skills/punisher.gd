extends DnfSkill
## 6 踏射 Punisher  指令：→↓ + Z   决斗场 Lv10  CD 6s
## 原版：向前踩住 1 名敌人并连续射击，每发子弹产生冲击波伤害周围其他敌人。
## 数值（level row [54, 112, 4]，static data [5, 500]；[level property] 类型 0 = static data）：
##   prop(0)=sd(0)=5    发射子弹数
##   prop(1)=lv(0)=54   每发物理攻击力 %   prop(2)=lv(2)=4 固定伤害
##   prop(3)=lv(1)=112  冲击波物理攻击力（固定伤害）
##   sd(1)=500 未确认（估：踩住后的准备时间 ms，未使用）
## 动作：trytread.ani（320ms，第 1 帧攻击框 = 踩的判定，trytread.atk [none]）
##       → 命中则抓取（owner.grab）并播放 treadshoot.ani（15 帧，第 8、12 帧为 10000ms 保持帧：
##         第 8 帧保持期间由程序开枪 prop(0) 发，第 12 帧直接跳过）
## 子弹：直接对被踩目标结算（BulletRevolver.atk 的数值 + 本技能威力）；
##       冲击波：treadshootsub.obj（300ms，[down] 推 100 浮 200），不打被踩的目标。
## 结束：放开目标并以冲击波攻击信息结算一次（击倒）。
## 估：SHOT_INTERVAL_MS、踩住时目标相对位置。

const SHOT_INTERVAL_MS := 130.0   # 估
const HOLD_FRAME := 8
const HOLD_FRAME2 := 12

var _target = null
var _shot_info: DnfAttackInfo


func on_start() -> void:
	_target = null
	vars["shots"] = 0
	play("trytread")
	var a := set_attack("trytread", 0.0, 0.0)
	a.is_grab = true
	a.can_hit_air = false
	a.can_hit_down = false
	a.hitstop_ms = 0.0


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	if phase == 0 and _target == null and owner.grab(t):
		_target = t
		owner.cur_atk = null


func on_ani_end() -> void:
	if phase == 0:
		if _target == null:
			finish()
			return
		phase = 1
		play("treadshoot")
		_shot_info = DnfAttackInfo.from_file(owner.cid, "po/attackinfo/bulletrevolver")
		_shot_info.power(prop(1), prop(2))
		_shot_info.source = key
		_shot_info.hitstop_ms = 0.0
	else:
		_release_final()
		finish()


func on_update(_dt: float) -> void:
	if phase != 1 or _target == null:
		return
	if _target.grabbed_by != owner:
		_target = null
		finish()
		return
	owner.hold_target(_target, Vector3(20, 0, 0))
	var a: DnfAni = owner.ani
	if a.index == HOLD_FRAME:
		var shots := int(vars["shots"])
		if shots < int(sd(0, 5.0)) and t_ms >= float(vars.get("next_ms", 0.0)):
			_shoot()
		elif shots >= int(sd(0, 5.0)) and t_ms >= float(vars.get("next_ms", 0.0)):
			a.set_frame(HOLD_FRAME + 1)
	elif a.index == HOLD_FRAME2:
		a.set_frame(HOLD_FRAME2 + 1)


func _shoot() -> void:
	vars["shots"] = int(vars["shots"]) + 1
	vars["next_ms"] = t_ms + SHOT_INTERVAL_MS
	var dmg: int = owner.world.apply_hit(owner, _target, _shot_info)
	owner.on_attack_hit(_target, _shot_info, dmg)
	var w = spawn("treadshootsub", Vector3(20, 0, 0), {"pct": 0.0, "fixed": prop(3)})
	w.hit_count[_target.get_instance_id()] = 1  # 冲击波不打被踩的目标
	w.max_hits = 1


## 放开目标并以冲击波攻击信息结算一次（击倒）。被打断时由内核 end_skill 放开，不结算。
func _release_final() -> void:
	if _target != null and _target.grabbed_by == owner:
		var t = _target
		owner.release_target(t)
		var fin := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/treadshootsub")
		fin.power(0.0, prop(3))
		fin.source = key
		owner.world.apply_hit(owner, t, fin)
	_target = null


func on_end(_interrupted: bool) -> void:
	_target = null
