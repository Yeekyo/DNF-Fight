extends DnfSkill
## 18 螺旋彗星落  指令：→↓→ + Z  决斗场 Lv17，CD 20s，MP 254.35
## 数值：prop(0)=lv0 抓取敌人物理攻击力 478（固定）  prop(1)=lv1 冲击波物理攻击力 287（固定）
##   prop(2)=lv2 敌人之间冲撞物理攻击力 96（1v1 用不到）；[static data] [720, 500, 200, 720, 850, 1200, 80, 200, 40, 100, 100]：
##   sd2=200 推测跳起高度（估），其余未用。
## 依据：skl 不引用动作；原版 APC 脚本 aicharacter/fighter/vilmark/key/spire.key 释放 skill:18 时对应的是
##   animation/tryjumpsuplex（300ms 起手 + 6×70ms，第 2~5 帧攻击框 = 抓取判定）→ animation/jumpsuplex
##   （8 帧：200 / 100 / [10000 上升保持] / 50×3 翻转 / [10000 下落保持] / [10000 落地]，第 4~6 帧攻击框），
##   落地冲击波 passiveobject/character/fighter/jumpsuplexsub.obj（3×66ms，±96，attackinfo/suplexsub 击倒）。
## 实现：抓住后抱着敌人垂直跳起到 RISE_H（RISE_MS），翻转三帧后头朝下砸落（FALL_SPEED），落地时 release_target
##   结算 prop(0)（击倒、无视霸体），同时生成冲击波 prop(1)（被砸的人不再吃冲击波）；落地帧停 LAND_HOLD 收招。
## 估：RISE_H / RISE_MS / FALL_SPEED / LAND_HOLD、抱持位置 HOLD_UP / HOLD_DOWN。

const RISE_H := 200.0
const RISE_MS := 400.0
const FALL_SPEED := 900.0
const LAND_HOLD := 300.0
const HOLD_UP := Vector3(25, 0, 40)
const HOLD_DOWN := Vector3(20, 0, -30)
## 特效：翻转起到砸地前身体周围的旋风 jumpsuplexrollover / rollunder（4×50 循环，under 在身后），
##   砸地时 jumpsuplexcrashover / crashunder 各播一次（under 在身后）。估：旋风从翻转持续到落地（原版下落也在转）。
const FX := "character/fighter/effect/animation/"

var _target = null
var _t0 := 0.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func on_start() -> void:
	_target = null
	phase = 0
	owner.vel = Vector3.ZERO
	play("tryjumpsuplex")


func on_update(dt: float) -> void:
	match phase:
		0:
			if owner.ani.has_atk():
				var t = owner.find_grab_target()
				if t != null and owner.grab(t):
					_target = t
					phase = 1
					owner.gravity_scale = 0.0
					play("jumpsuplex")
					owner.hold_target(t, Vector3(30, 0, 10))
		1:   # 起跳：第 0~1 帧原地，第 2 帧（保持帧）上升
			if owner.ani.index >= 2:
				phase = 2
				_t0 = t_ms
			_hold(HOLD_UP)
		2:
			var k := clampf((t_ms - _t0) / RISE_MS, 0.0, 1.0)
			owner.vel = Vector3.ZERO
			owner.pos.z = RISE_H * sin(k * PI / 2.0)
			_hold(HOLD_UP)
			if k >= 1.0:
				phase = 3
				owner.ani.set_frame(3)
				owner.set_buff_fx("spire_roll", {"loop": [{"ani": FX + "jumpsuplexrollunder.ani", "back": true},
					{"ani": FX + "jumpsuplexrollover.ani"}]})
		3:   # 翻转（第 3~5 帧）后第 6 帧（保持）砸落
			owner.vel = Vector3.ZERO
			_hold(HOLD_DOWN if owner.ani.index >= 5 else HOLD_UP)
			if owner.ani.index >= 6:
				phase = 4
		4:
			owner.vel = Vector3(0, 0, -FALL_SPEED)
			_hold(HOLD_DOWN)
			if owner.pos.z <= 0.0:
				_slam()
		5:
			if t_ms - _t0 >= LAND_HOLD:
				finish()


func _hold(off: Vector3) -> void:
	if _target != null:
		var z: float = maxf(0.0, owner.pos.z + off.z) - owner.pos.z
		owner.hold_target(_target, Vector3(off.x, off.y, z))


func _slam() -> void:
	phase = 5
	_t0 = t_ms
	owner.pos.z = 0.0
	owner.vel = Vector3.ZERO
	owner.ani.set_frame(7)
	owner.clear_buff_fx("spire_roll")
	owner.fx_once({"ani": FX + "jumpsuplexcrashunder.ani", "back": true})
	owner.fx_once({"ani": FX + "jumpsuplexcrashover.ani"})
	var t = _target
	_target = null
	if t == null:
		return
	owner.hold_target(t, Vector3(20, 0, 0))
	var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/jumpsuplex")
	info.power(0.0, prop(0, 478.0))
	info.reaction = "down"
	info.lift_up = 120.0
	info.is_grab = true
	info.ignore_super_armor = true
	info.source = key
	owner.release_target(t, info)
	var wave := spawn("jumpsuplexsub", Vector3(20, 0, 0), {"pct": 0.0, "fixed": prop(1, 287.0), "max_hits": 1})
	wave.hit_count[t.get_instance_id()] = 1


func on_landed() -> void:
	if phase == 4:
		_slam()


func on_ani_end() -> void:
	if phase == 0:
		finish()


func on_end(_interrupted: bool) -> void:
	owner.gravity_scale = 1.0
	owner.clear_buff_fx("spire_roll")
	if _target != null:
		owner.release_target(_target)
		_target = null
