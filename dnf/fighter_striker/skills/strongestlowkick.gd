extends DnfSkill
## 71 武神强踢（觉醒）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 140s，MP 900
## 数值：prop(0)=lv(0) 攻击力%（522%，说明写“<int>物攻”，按物理百分比处理）  prop(1)=lv(1) 吸附敌人的范围 px（480）
##       prop(2)=lv(4)×0.1 降低敌人攻击速度%（50%）  prop(3)=lv(7) 降低攻击速度的效果范围 px（200）
##       prop(4)=lv(5)×0.001 吸附敌人的时间上限（5 秒）
##       决斗场等级行共 11 列 [522,480,60,40,500,5000,300,200,50,50,30]，lv(2)/lv(3)/lv(6)/lv(8~10) 说明里没有对应项；
##       地震余波 po/strongestlowkicksub 的威力取 lv(2)=60%（估）。
## [static data] [5, 150]：含义不明（未用）。
## 流程（全程 dt=1 霸体）：
##   1) animation/strongestlowkickstamp（100×3 + 500ms）：第 2 帧震地，前方 prop(1) 范围内的敌人进入僵直（程序结算，1 点伤害），
##      prop(3) 范围内的敌人攻击速度降低 prop(2)%（持续 prop(4) 秒，估）；
##   2) animation/strongestlowkickready（7×100ms）：把僵直中的敌人吸到身前 PULL_DX 处；
##   3) animation/strongestlowkick（攻击框第 3~4 帧）+ attackinfo/strongestlowkick（击倒）：最强下段踢，
##      第 4 帧生成 po/strongestlowkicksub（前后 480px 的贴地震波，击倒）。
## 估：吸附速度 PULL_SPEED、目标吸到身前的距离 PULL_DX、纵深范围 RANGE_Y、震地僵直时间（覆盖到踢出为止）。

const PULL_SPEED := 700.0
const PULL_DX := 55.0
const RANGE_Y := 120.0

var _pulled: Array = []


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_pulled = []
	phase = 0
	play("strongestlowkickstamp")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 0 and i == 2:
		_stamp()
	elif phase == 2 and i == 4:
		spawn("strongestlowkicksub", Vector3(40, 0, 0), {"pct": lv(2, 60.0)})


func _stamp() -> void:
	if owner.world == null:
		return
	var stun := DnfAttackInfo.new()
	stun.reaction = "damage"
	stun.power(0.0, 0.0)
	stun.force_hit_stun_ms = 2000.0  # 估：覆盖 吸附(700ms)+踢出前摇
	stun.ignore_super_armor = true
	stun.hitstop_ms = 0.0
	stun.source = key
	for t in owner.world.enemies_of(owner):
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if t.is_invincible() or absf(t.pos.y - owner.pos.y) > RANGE_Y:
			continue
		if absf(dx) <= prop(3, 200.0) and owner.has_method("add_rate_debuff"):
			owner.add_rate_debuff(t, "attack_rate", 1.0 - prop(2, 50.0) / 100.0, prop(4, 5.0) * 1000.0)
		if dx >= -20.0 and dx <= prop(1, 480.0) and t.pos.z < 1.0 and t.state != DnfCharacter.State.DOWN:
			owner.world.apply_hit(owner, t, stun)
			_pulled.append(t)


func on_update(dt: float) -> void:
	if phase != 1:
		return
	var goal_x: float = owner.pos.x + PULL_DX * owner.facing
	for t in _pulled:
		if not is_instance_valid(t) or t.state != DnfCharacter.State.HIT:
			continue
		t.pos.x = move_toward(t.pos.x, goal_x, PULL_SPEED * dt / 1000.0)
		t.pos.y = move_toward(t.pos.y, owner.pos.y, PULL_SPEED * 0.5 * dt / 1000.0)
		t.vel = Vector3.ZERO


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			play("strongestlowkickready")
		1:
			phase = 2
			play("strongestlowkick")
			set_attack("strongestlowkick", prop(0, 522.0))
		_:
			finish()
