extends "res://dnf/priest_avenger/avenger_skill.gd"
## 115 厄运之轮  指令：↑→ + Z  决斗场 Lv22，CD 16s（跳跃中也可以用）
## skl：利用恶魔的力量将自身变为巨大的齿轮，向前高速旋转并攻击敌人，使其受到多段暗属性魔法伤害。按方向键可以改变齿轮的攻击方向。
## 数值：prop(0)=lv0 齿轮多段魔法攻击力 96%；prop(1)=lv1 移动距离 400px。sd：[450, 10, 400, 120]（估：速度 450、
##       最多 10 段、距离 400、每段间隔 120ms）。
## ani：fastmove1（320ms 变身齿轮）→ fastmove3（6 帧，攻击框 166×34，滚动中循环）→ fastmove4（480ms 停下）。atk fastmove（击倒，推 260 浮空 130）。
## 实现：滚动段按 sd0 速度前进，滚满 prop(1) 距离或 sd1 段后停下；每 sd3 毫秒清一次命中表（多段）；
##   按住上 / 下改变纵深方向（估：纵深速度 = 横向速度的 40%）。空中施放时在空中水平滚动（不受重力），停下后下落。

var _dist := 0.0
var _hits := 0
var _next_reset := 0.0
var _old_grav := 1.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK, DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func on_start() -> void:
	_dist = 0.0
	_hits = 0
	_old_grav = owner.gravity_scale
	owner.gravity_scale = 0.0
	owner.vel = Vector3.ZERO
	play("fastmove1")


func on_update(dt: float) -> void:
	if phase != 1:
		owner.vel = Vector3.ZERO
		return
	var v := sd(0, 450.0)
	owner.vel.x = v * owner.facing
	owner.vel.y = owner.inp.axis_y() * v * 0.4
	owner.vel.z = 0.0
	_dist += v * dt / 1000.0
	if t_ms >= _next_reset:
		_next_reset = t_ms + sd(3, 120.0)
		owner.reset_hits()
	if _dist >= prop(1, 400.0) or _hits >= int(sd(1, 10.0)):
		phase = 2
		owner.vel = Vector3.ZERO
		owner.cur_atk = null
		owner.gravity_scale = _old_grav
		play("fastmove4")


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	_hits += 1


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			_next_reset = t_ms + sd(3, 120.0)
			play("fastmove3")
			owner.ani.loop = true
			set_attack("fastmove", prop(0, 96.0))
		1:
			owner.ani.set_frame(0)
		_:
			finish()


func on_end(_interrupted: bool) -> void:
	owner.gravity_scale = _old_grav
	owner.vel.x = 0.0
	owner.vel.y = 0.0
