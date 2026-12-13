extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 8 虎袭  指令：→↓ + Z   决斗场 Lv25，CD 6s，MP 63（投技）
## 数值：prop(0)=lv(3) 跑动中撞到敌人 88% + prop(1)=lv(2) 88；prop(2)=sd(3) 跑动中攻击次数 2；
##       prop(3)=lv(1) 扔开抓住的敌人 138% + prop(4)=lv(0) 138；prop(5)=lv(5) 间接（被扔的人撞到别人）69% + prop(6)=lv(4) 69；
##       prop(7)=sd(8) 追加操作攻击力上升率 20%（冲刺中连按 Z，估：最多一次）。
## 流程（原版动作）：smashertrygrab（单帧 300ms 抓取框）→ 抓到：smashersuccessgrab（500ms 扛起）→
##       smasherdash（第 0 帧 10000ms 由程序控制：扛着目标向前冲刺，撞到的其他敌人吃 smasherbodyhit）→ 扔出（smasherthrow）。
##       没抓到：动作结束收招。
## 估：冲刺时长 = sd(0) 600ms、冲刺速度 DASH_SPEED、扛起 / 扔出的位置、扔出的击飞。

const DASH_SPEED := 520.0           # 估
const HOLD := Vector3(30, 0, 70)    # 估：扛在肩上
const THROW_PUSH := 450.0           # 估
const THROW_LIFT := 260.0           # 估

var _target = null
var _body = null
var _bonus := false


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	_body = null
	_bonus = false
	owner.vel = Vector3.ZERO
	play("smashertrygrab")


func on_update(_dt: float) -> void:
	match phase:
		0:
			var t = owner.find_grab_target()
			if t != null and owner.grab(t):
				_target = t
				phase = 1
				play("smashersuccessgrab")
		1:
			if _target != null:
				owner.hold_target(_target, HOLD)
		2:
			if _target != null:
				owner.hold_target(_target, HOLD)
			move_forward(DASH_SPEED)
			if owner.inp.pressed(DnfInput.Key.SKILL):
				owner.inp.consume(DnfInput.Key.SKILL)
				_bonus = true
			if t_ms - float(vars.get("dash_t", 0.0)) >= sd(0, 600.0):
				_throw()


func on_ani_end() -> void:
	match phase:
		0:
			finish()
		1:
			phase = 2
			vars["dash_t"] = t_ms
			play("smasherdash")
			_body = spawn("po/smasherbodyhit", Vector3(40, 0, 0), {"pct": prop(0, 88.0), "fixed": prop(1, 88.0),
				"follow_owner": true, "life_ms": sd(0, 600.0), "max_hits": int(prop(2, 2.0)), "hit_interval_ms": 200.0})
			if _target != null and _body != null:
				_body.hit_count[_target.get_instance_id()] = 99   # 扛着的人不吃撞击
		3:
			finish()


func _throw() -> void:
	phase = 3
	owner.vel = Vector3.ZERO
	if _body != null and is_instance_valid(_body):
		_body.kill()
	owner.ani.set_frame(1)   # smasherdash 第 1 帧（200ms）= 扔出
	if _target == null:
		return
	var t = _target
	_target = null
	owner.hold_target(t, Vector3(60, 0, 40))
	var mult := 1.0 + (prop(7, 20.0) / 100.0 if _bonus else 0.0)
	var info := make_info("attackinfo/smasherthrow", prop(3, 138.0) * mult, prop(4, 138.0) * mult)
	info.reaction = "down"
	info.push_aside = THROW_PUSH
	info.lift_up = THROW_LIFT
	info.is_grab = true
	info.ignore_super_armor = true
	owner.release_target(t, info)


func on_end(_interrupted: bool) -> void:
	if _target != null and is_instance_valid(_target):
		owner.release_target(_target)
	_target = null
	if _body != null and is_instance_valid(_body):
		_body.kill()
