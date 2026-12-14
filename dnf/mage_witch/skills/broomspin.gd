extends "res://dnf/mage_witch/witch_skill.gd"
## 98 旋转扫把  (在空中) Z   决斗场 Lv10，CD 20s，读条 500ms（光电鳗系列）
## 原版：空中骑扫把旋转，多段光属性攻击；旋转时连续按键加快旋转、打更多段；落地生成冲击波，并按几率使自己进入混乱，
##   混乱时回复 HP / MP。
## 数值（level property）：旋转魔法 lv(0)%（31%）；冲击波 lv(1)（62，固定）；混乱时 HP / MP 回复 lv(3) / lv(4)（328）；
##   混乱几率 sd(4)×0.1%（10%）。[static data]：sd(0) 旋转时间 1000ms、sd(1) 多段间隔 200ms、sd(5) 混乱 3000ms、
##   sd(6) 下降速度 350（以上几项按名称推测，估）。
## 动作：broomspinready（起手）→ broomspindelay（慢转，循环带攻击框）/ broomspinattack（连按后的快转）→ 落地 broomspintumble；
##   atk broomspin（光属性）；冲击波 po/broomspincrash；光效 effect/broomspin/ready、delay（慢转）/ attack（快转）。
## 实现：空中悬停旋转 sd(0)ms，每 sd(1)ms 重置命中（连按 Z 后间隔减半并换快转动作），之后以 sd(6) 下降，落地出冲击波。
##   在地面被强制施放（AI / 测试）时先抬到 LIFT_Z（估）。“感电 Lv 增加”未做。

const LIFT_Z := 90.0   # 估

var _fast := false
var _acc := 0.0


func setup() -> void:
	element = "light"
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]   # 只能在空中（AI / 测试在地面强制施放时先抬到 LIFT_Z，见 on_start）


func want_trigger(inp: DnfInput) -> bool:
	return owner.is_airborne() and inp.pressed(K.SKILL) and owner.state in [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func trigger_priority() -> int:
	return 20


func on_start() -> void:
	phase = P_CUSTOM
	_fast = false
	_acc = 0.0
	owner.inp.consume(K.SKILL)
	if owner.pos.z < LIFT_Z:
		owner.pos.z = LIFT_Z
	owner.vel = Vector3.ZERO
	owner.gravity_scale = 0.0
	play("animation/broomspinready")
	owner.fx_once({"ani": FX + "broomspin/ready.ani"})
	vars["spin"] = false


func on_ani_end() -> void:
	if not vars.get("spin", false):
		vars["spin"] = true
		_spin_motion()
	elif vars.get("landed", false):
		finish()


func _spin_motion() -> void:
	play("animation/broomspinattack" if _fast else "animation/broomspindelay")
	owner.ani.loop = true
	set_attack("attackinfo/broomspin", lv(0, 31.0))
	# 慢转 broomspindelay 配 effect/broomspin/delay（同 200ms 两帧），连按后的快转配 attack
	owner.set_buff_fx("broomspin", {"loop": [{"ani": FX + ("broomspin/attack.ani" if _fast else "broomspin/delay.ani")}]})


func on_update(dt: float) -> void:
	if not vars.get("spin", false) or vars.get("landed", false):
		return
	if owner.inp.pressed(K.SKILL) and not _fast:
		owner.inp.consume(K.SKILL)
		_fast = true
		_spin_motion()
	_acc += dt
	var gap := sd(1, 200.0) * (0.5 if _fast else 1.0)
	if _acc >= gap:
		_acc = 0.0
		owner.reset_hits()
	owner.vel.x = owner.inp.axis_x() * 120.0
	if t_ms >= sd(0, 1000.0) + 160.0:
		owner.vel.z = -sd(6, 350.0)
	if owner.pos.z <= 0.5 and t_ms > sd(0, 1000.0):
		_land()


func on_landed() -> void:
	if vars.get("spin", false) and not vars.get("landed", false):
		_land()


func _land() -> void:
	vars["landed"] = true
	owner.pos.z = 0.0
	owner.vel = Vector3.ZERO
	owner.gravity_scale = 1.0
	owner.clear_buff_fx("broomspin")
	owner.cur_atk = null
	spawn("po/broomspincrash", Vector3.ZERO, {"pct": 0.0, "fixed": lv(1, 62.0), "max_hits": 1})
	play("animation/broomspintumble")
	if owner.world.roll(sd(4, 100.0) * 0.1):
		owner.apply_status("confuse", sd(5, 3000.0), {}, owner)
		owner.hp = minf(owner.hp_max, owner.hp + lv(3, 328.0))
		owner.mp = minf(owner.mp_max, owner.mp + lv(4, 328.0))


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	owner.gravity_scale = 1.0
	owner.clear_buff_fx("broomspin")
