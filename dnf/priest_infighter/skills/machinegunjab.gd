extends "res://dnf/priest_infighter/infighter_skill.gd"
## 78 刺拳猛击  指令：↑→→ + Z   决斗场 Lv15，CD 10s，MP 151
## 数值：prop(0)=lv(0) 刺拳连击 31%；prop(1)=lv(1) 最后捶击 93%；prop(2)=lv(2) 追击攻击 113%；prop(3)=sd(2) 连击次数上限 10。
##       sd(0)=5（估：基础刺拳次数）。
## 原版说明：用极快的刺拳给予敌人多次伤害，最后再用捶击攻击前面的敌人。
## ani：machinegunjab（决斗场版 4 帧 280ms 循环，每帧一拳）→ machinegunjabfinish（决斗场版，第 1~2 帧捶击，atk machinegunjabfinish：击倒、反弹）
##      → machinegunjabappend（第 1~3 帧上勾，atk machinegunjabappend：击倒、上挑）。
## 实现：先打基础 5 拳，连打 Z / X 每次加 1 拳，最多 10 拳；捶击时按 X 接追击上勾（估：追击的触发条件）。
## 技巧精通（Lv ≥ sd(3)=7）：刺拳期间把前方 prop(5)=300px 内的地面敌人往拳前吸附。
## 光效 character/priest/effect/animation/machinegunjab/jab（刺拳期间，循环）、finish1/2、upper1/2。

const PULL_PX_PER_S := 400.0   # 估：吸附速度
const JAB_REACH := 70.0        # 估：吸附停下的距离

var _jabs := 0
var _limit := 5


func setup() -> void:
	turn_on_start = true
	enable_cancel()


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_jabs = 0
	_limit = int(sd(0, 5.0))
	play("machinegunjab")
	owner.set_buff_fx("machinegunjab", {"loop": [{"ani": fx_path("machinegunjab/jab")}]})


func on_frame(i: int, _f: Dictionary) -> void:
	if phase != 0:
		return
	if _jabs >= _limit:
		_finish_part()
		return
	_jabs += 1
	owner.reset_hits()
	set_attack("machinegunjab", prop(0, 31.0))


func on_update(dt: float) -> void:
	if phase == 0:
		for k in [DnfInput.Key.SKILL, DnfInput.Key.ATTACK]:
			if owner.inp.pressed(k, 120.0):
				owner.inp.consume(k)
				_limit = mini(int(prop(3, 10.0)), _limit + 1)
		if technical_on(3):
			_pull(dt)
	elif phase == 1 and owner.inp.pressed(DnfInput.Key.ATTACK, 200.0):
		owner.inp.consume(DnfInput.Key.ATTACK)
		vars["append"] = true


func _pull(dt: float) -> void:
	var t = passive("technicalmastery")
	var reach: float = t.prop(5, 300.0)
	for e in owner.world.enemies_of(owner):
		if e.state in [DnfCharacter.State.DEAD, DnfCharacter.State.AIR, DnfCharacter.State.DOWN, DnfCharacter.State.GRABBED] or e.is_airborne():
			continue
		var dx: float = (e.pos.x - owner.pos.x) * owner.facing
		if dx > JAB_REACH and dx < reach and absf(e.pos.y - owner.pos.y) < 60.0:
			e.pos.x -= minf(dx - JAB_REACH, PULL_PX_PER_S * dt / 1000.0) * owner.facing


func _finish_part() -> void:
	phase = 1
	owner.clear_buff_fx("machinegunjab")
	play("machinegunjabfinish")
	set_attack("machinegunjabfinish", prop(1, 93.0))
	owner.fx_once({"ani": fx_path("machinegunjab/finish1")})
	owner.fx_once({"ani": fx_path("machinegunjab/finish2")})


func on_ani_end() -> void:
	if phase == 1 and vars.get("append", false):
		phase = 2
		play("machinegunjabappend")
		set_attack("machinegunjabappend", prop(2, 113.0))
		owner.fx_once({"ani": fx_path("machinegunjab/upper1")})
		owner.fx_once({"ani": fx_path("machinegunjab/upper2")})
		return
	if phase == 0:
		return   # 循环动作不会结束
	finish()


func on_end(_interrupted: bool) -> void:
	owner.clear_buff_fx("machinegunjab")
