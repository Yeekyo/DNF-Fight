extends DnfSkill
## 62 空绞锤  指令：（跳跃状态下）C  决斗场 Lv20，CD 8s，MP 118.84
## 数值：prop(0)=lv0 物理攻击力 399（固定）  prop(1)=lv1 冲击波物理攻击力 239（固定）
##   prop(2)=sd3 夹住浮空的敌人时攻击力增加率 15%；[static data] [500, 500, 250, 15]（前三项未用）。
## 原版：空中用双腿夹住敌人（可以夹浮空的敌人）→ 翻身把敌人头朝下砸到地面，落点冲击波。
##   动作：animation/trylegsuplex（单帧 50ms 攻击框 = 夹取判定）→ legsuplexkick（300 / 120 / 80ms，夹住）
##   → legsuplexthrow（300 / 80 / 80 / [8000 下落保持]，翻身砸落）；冲击波 passiveobject/character/fighter/legsuplexsub.obj
##   （3 帧，±87，attackinfo/suplexsub 击倒）。
## 实现：空中按 C 触发；夹取判定窗口 GRAB_MS（单帧 50ms 太短，按原版手感放宽，估），夹住后悬停播放 kick，
##   接 throw 下落（FALL_SPEED），落地 release_target 结算 prop(0)（夹的是浮空敌人则 ×(1+prop(2)%)，击倒、无视霸体），
##   同时生成冲击波 prop(1)。没夹到：直接结束、正常下落。
## 估：GRAB_MS、FALL_SPEED、夹持位置 HOLD。

const GRAB_MS := 150.0
const FALL_SPEED := 700.0
const HOLD := Vector3(30, 0, -20)

var _target = null
var _air := false


func setup() -> void:
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func want_trigger(inp: DnfInput) -> bool:
	if owner.pos.z > 20.0 and inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		return true
	return false


func on_start() -> void:
	_target = null
	_air = false
	phase = 0
	owner.vel = Vector3(owner.vel.x * 0.3, 0, 0)
	owner.gravity_scale = 0.0
	play("trylegsuplex")


func on_update(_dt: float) -> void:
	match phase:
		0:
			var t = owner.find_grab_target_ex(true) if owner.has_method("find_grab_target_ex") else owner.find_grab_target()
			if t != null:
				var was_air: bool = t.pos.z > 1.0 or t.state == DnfCharacter.State.AIR
				var ok: bool = owner.grab_ex(t, true) if owner.has_method("grab_ex") else owner.grab(t)
				if ok:
					_target = t
					_air = was_air
					phase = 1
					play("legsuplexkick")
			elif t_ms >= GRAB_MS:
				finish()
		1:
			owner.vel = Vector3.ZERO
			_hold()
		2:
			owner.vel = Vector3(0, 0, -FALL_SPEED)
			_hold()
			if owner.pos.z <= 0.0:
				_slam()


func _hold() -> void:
	if _target != null:
		var z: float = maxf(0.0, owner.pos.z + HOLD.z) - owner.pos.z
		owner.hold_target(_target, Vector3(HOLD.x, 0, z))


func on_ani_end() -> void:
	if phase == 1:
		phase = 2
		play("legsuplexthrow")
	elif phase == 3:
		finish()


func on_landed() -> void:
	if phase == 2:
		_slam()


func _slam() -> void:
	phase = 3
	owner.pos.z = 0.0
	owner.vel = Vector3.ZERO
	owner.gravity_scale = 1.0
	var t = _target
	_target = null
	if t != null:
		if owner.world != null:   # 砸地火花 legsuplexcrash（与 legsuplexroll 同一图集，以身体原点为锚）
			owner.world.play_fx("character/fighter/effect/animation/legsuplexcrash.ani", owner.pos, owner.facing, {})
		owner.hold_target(t, Vector3(HOLD.x, 0, 0))
		var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/legsuplexkick")
		info.power(0.0, prop(0, 399.0) * (1.0 + (prop(2, 15.0) / 100.0 if _air else 0.0)))
		info.reaction = "down"
		info.lift_up = 120.0
		info.is_grab = true
		info.ignore_super_armor = true
		info.source = key
		owner.release_target(t, info)
		var wave := spawn("legsuplexsub", Vector3(HOLD.x, 0, 0), {"pct": 0.0, "fixed": prop(1, 239.0), "max_hits": 1})
		wave.hit_count[t.get_instance_id()] = 1
		if owner.world != null:   # 冲击波物件自身无图；原版画面 legsuplexsubeffect1/2（crashwave）
			for n in ["legsuplexsubeffect1.ani", "legsuplexsubeffect2.ani"]:
				owner.world.play_fx("passiveobject/character/fighter/animation/" + n, wave.pos, owner.facing)
	finish()


func on_end(_interrupted: bool) -> void:
	owner.gravity_scale = 1.0
	if _target != null:
		owner.release_target(_target)
		_target = null


## 冒烟测试前置：跳到空中，目标在身前同高度浮空（验证能夹住浮空敌人）。
func smoke_prepare(target) -> void:
	owner.pos.z = 90.0
	owner.vel = Vector3.ZERO
	owner.state = DnfCharacter.State.JUMP
	if target != null:
		target.pos = owner.pos + Vector3(30.0 * owner.facing, 0, 0)
		target.state = DnfCharacter.State.AIR
