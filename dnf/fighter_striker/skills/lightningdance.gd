extends DnfSkill
## 68 闪电之舞  指令：←→→ + Z  决斗场 Lv6，CD 20s
## 数值：prop(0)=lv(0) 移动攻击次数上限（10）  prop(1)=lv(1) 每次移动时的攻击力%（55%，说明写“武器物攻”，按物理百分比处理）
## [static data] [350, 120, 0]（pvp 段；地下城段为 [350,130,400]）：推测 sd(0)=350 搜索敌人的横向范围 px、
## sd(1)=120 纵深范围 px（估，按此使用）。
## skl 说明：“向前方敌人击出踢脚，利用反作用力像闪电一般在一定范围内的多数敌人间移动并造成伤害；
##   周围没有敌人或移动攻击达到一定次数后停止；无法攻击透明、无敌或一定高度以上的敌人。”
## ani：skl 没有专用动作（原版是程序控制的残影瞬移），这里：起手踢用 animation/singlekick，
##      每次瞬移攻击用 animation/attack4（踢腿）×1.6 速（估）；瞬移期间无敌（估）。
## atk：attackinfo/lightningdance（站立硬直、lift_up 方向，推 50 / 浮空 50 → 地面目标会被轻微挑起）。
## 估：MAX_Z 可攻击的目标最大高度；瞬移落点在目标两侧交替，距离 45px。
## 移动：不在一帧内瞬移（画面上像闪现），用 DASH_MS 内高速冲到落点（dash 动作），到达后再出踢（估）。

const U := preload("res://dnf/fighter_striker/striker_util.gd")
const MAX_Z := 150.0
const SIDE_DX := 45.0
const MOVE_SPEED := 1.6
const DASH_MS := 80.0      # 估：每次移动的耗时
## 特效：每次冲刺在起点播电光残影 lightningdancemove1~4（图长 70/150/230/310px，按冲刺距离选最接近的一张；
##   图以原点为中心旋转 180°，光球在原点、光尾朝前方，所以朝向取冲刺方向）；每次命中在目标处播电击 lightningdancehit。
const FX := "character/fighter/effect/animation/"
const MOVE_LENS := [70.0, 150.0, 230.0, 310.0]
const HIT_DZ := 45.0       # 估：电击图以原点为中心，放在目标身体中部

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _dash_ms := 0.0

var _moves := 0
var _side := 1


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_moves = 0
	_side = -1
	phase = 0
	play("singlekick")
	set_attack("lightningdance", prop(1, 55.0))


func on_ani_end() -> void:
	if phase != 2:
		_next_move()


func on_update(dt: float) -> void:
	if phase != 2:
		return
	_dash_ms += dt
	var k := clampf(_dash_ms / DASH_MS, 0.0, 1.0)
	owner.pos.x = lerpf(_from.x, _to.x, k)
	owner.pos.y = lerpf(_from.y, _to.y, k)
	if k >= 1.0:
		_kick()


func _next_move() -> void:
	if _moves >= int(prop(0, 10.0)):
		finish()
		return
	var t = U.nearest_enemy(owner, sd(0, 350.0), sd(1, 120.0), false, MAX_Z)
	if t == null:
		finish()
		return
	_moves += 1
	phase = 2
	# 冲到目标一侧（两侧交替），面向目标
	_side = -_side
	_from = owner.pos
	_to = Vector3(t.pos.x + _side * SIDE_DX, t.pos.y, owner.pos.z)
	_dash_ms = 0.0
	owner.facing = 1 if _to.x >= _from.x else -1
	_move_fx()
	owner.cur_atk = null
	owner.invincible_ms = maxf(owner.invincible_ms, DASH_MS + 150.0)
	play("dash", "none")


func _kick() -> void:
	phase = 1
	owner.facing = -_side
	play("attack4")
	owner.ani.speed *= MOVE_SPEED
	set_attack("lightningdance", prop(1, 55.0))


## 冲刺残影：按冲刺距离选最接近的 moveN，在起点按冲刺方向播放。
func _move_fx() -> void:
	if owner.world == null:
		return
	var dist := Vector2(_to.x - _from.x, _to.y - _from.y).length()
	var best := 0
	for i in MOVE_LENS.size():
		if absf(float(MOVE_LENS[i]) - dist) < absf(float(MOVE_LENS[best]) - dist):
			best = i
	owner.world.play_fx(FX + "lightningdancemove%d.ani" % (best + 1), _from, owner.facing, {})


func on_hit(target, _info, _dmg) -> void:
	if owner.world != null and target != null:
		var at: Vector3 = target.pos + Vector3(0, 0, HIT_DZ)
		owner.world.play_fx(FX + "lightningdancehit.ani", at, owner.facing, {})
