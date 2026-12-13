extends DnfSkill
## 17 鹰踏  指令：(空中) Z  决斗场 Lv13，CD 7s
## 数值：prop(0)=lv(0) 物理攻击力%（92%）  prop(1)=lv(3) 固定值（+13）  prop(2)=lv(1) 踩踏次数上限（3）
##       prop(3)=lv(2) 最后踩踏攻击力%（235%）  prop(4)=lv(4) 最后踩踏固定值（+13）
## [static data] sd(0)=-850：推测为下踩的竖直速度 px/s（估，按此使用）。
## 流程（原版：空中向斜下方踩，踩中敌人后弹起继续踩，最后一下是重踩）：
##   - animation/stomp（攻击框第 2~3 帧，第 3 帧 550ms 为下落保持）+ attackinfo/stomp：第 0~1 帧空中蓄势，第 2 帧起以 sd(0) 向下俯冲；
##   - 踩中 → 弹起（估：BOUNCE_VZ），次数 < 上限-1 时再踩一次；达到上限-1 时进入 animation/stompfinish：
##     第 1 帧 [SET FLAG]1 空中停顿 400ms，第 2 帧 [SET FLAG]2 俯冲 + attackinfo/stompfinish（235%）；
##   - 落地即结束。

const BOUNCE_VZ := 420.0     # 估：踩中后弹起速度
const DIVE_VX := 120.0       # 估：俯冲时的前进速度

var _count := 0
var _bounce := false


func setup() -> void:
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func trigger_priority() -> int:
	return 60  # 空中 Z：优先于其它以 Z 结尾的指令（它们都只能在地面用）


func extra_condition() -> bool:
	return owner.pos.z > 20.0


func on_start() -> void:
	_count = 0
	_stomp()


func _stomp() -> void:
	_bounce = false
	reset_hits_all()
	if _count >= int(prop(2, 3.0)) - 1:
		phase = 1
		play("stompfinish")
		set_attack("stompfinish", prop(3, 235.0), prop(4, 13.0))
		owner.vel = Vector3.ZERO
		owner.gravity_scale = 0.0
	else:
		phase = 0
		play("stomp")
		set_attack("stomp", prop(0, 92.0), prop(1, 13.0))
		owner.vel = Vector3.ZERO
		owner.gravity_scale = 0.0  # 第 0~1 帧（100ms）空中蓄势，第 2 帧（攻击框出现）开始俯冲


func _dive() -> void:
	owner.gravity_scale = 1.0
	owner.vel = Vector3(DIVE_VX * owner.facing, 0, sd(0, -850.0))


func reset_hits_all() -> void:
	owner.reset_hits()


func on_frame(i: int, f: Dictionary) -> void:
	if phase == 1 and int(f.get("flag", -1)) == 2:
		_dive()
	elif phase == 0 and i == 2 and not _bounce:
		_dive()


func on_update(_dt: float) -> void:
	# 下落保持帧：没落地前停在最后一帧
	if owner.ani.index == owner.ani.frame_count() - 1:
		owner.ani.hold()
	if _bounce and owner.vel.z <= 0.0:
		_count += 1
		_stomp()
	if t_ms > 3000.0:  # 防卡死
		finish()


func on_hit(_target, _info, _dmg) -> void:
	if phase == 0 and not _bounce:
		_bounce = true
		owner.vel = Vector3(0, 0, BOUNCE_VZ)
		owner.ani.set_frame(0)
		owner.cur_atk = null
	elif phase == 1:
		owner.vel.z = maxf(owner.vel.z, 200.0)  # 估：重踩后轻微弹开
		owner.vel.x = -60.0 * owner.facing
		owner.cur_atk = null


func on_ani_end() -> void:
	pass  # 落地才结束


func on_landed() -> void:
	owner.gravity_scale = 1.0
	if _bounce:
		return
	owner.vel = Vector3.ZERO
	finish()


func on_end(_i: bool) -> void:
	owner.gravity_scale = 1.0


func smoke_prepare(_target) -> void:
	owner.pos.z = 150.0
	owner.vel.z = 0.0
	owner.state = DnfCharacter.State.JUMP
