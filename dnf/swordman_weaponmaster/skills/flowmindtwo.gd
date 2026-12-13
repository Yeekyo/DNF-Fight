extends DnfSkill
## 108 流心 : 跃  指令：([流心]动作中) C，(追加操作) X    决斗场 Lv15  CD = lv(1) = 5152ms  MP 94.93
## 数值：prop(0) = lv(0) 普通攻击力 181%（物理）
##       太刀/短剑多段次数 = sd(7) = 2；多段攻击力（与普通攻击力相乘）= sd(13) = 70%
##       钝器冲击波（lv(2) 范围、lv(3) 固定伤害、po/flowmindtwobluntsub）太刀不用。
## [static data] sd(0)=300 前跃横向速度 px/s（估）；sd(1)=200 未用
## ani：flowmindtwojump（300ms 起跳）→（空中按 X）flowmindtwoattack1（第 0~3 帧攻击框，下劈）→ flowmindtwolanding
##      flowmindtwoattack2（反弹 bounce）为钝器版本，未用。
## atk：flowmindtwoattack1（主斩：击倒，推 50）、flowmindtwoattack3（太刀多段：浮空 200，硬直 ×1.3）
## 行为：流心中按 C 向前轻跳（可按上下移动纵深），空中按 X 向下劈砍，落地收招；不按 X 则直接落地。
## 估：JUMP_VZ、DIVE_VZ、纵深速度。测试（smoke）时自动追加 X（auto_attack）。

const JUMP_VZ := 620.0     # 估：起跳竖直速度（高约 105px）
const DIVE_VZ := -500.0    # 估：下劈时竖直速度
const Y_SPEED := 120.0     # 估：空中纵深移动速度

var auto_attack := false


func setup() -> void:
	usable_states = []


func trigger_priority() -> int:
	return 150


func cool_ms() -> float:
	return lv(1, 5152.0)


func extra_condition() -> bool:
	var fm = owner.cur_skill
	return fm != null and fm.key == "flowmind" and fm.in_stance()


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		return true
	return false


func smoke_prepare(_target) -> void:
	auto_attack = true


func on_start() -> void:
	phase = 0
	play("flowmindtwojump", "none")
	owner.vel = Vector3(sd(0, 300.0) * owner.facing, 0, JUMP_VZ)
	owner.pos.z = maxf(owner.pos.z, 0.01)


func on_update(_dt: float) -> void:
	if phase == 0:
		owner.vel.y = owner.inp.axis_y() * Y_SPEED
		var want: bool = owner.inp.pressed(DnfInput.Key.ATTACK)
		if auto_attack and owner.vel.z <= 0.0:
			want = true
		if want and owner.is_airborne():
			owner.inp.consume(DnfInput.Key.ATTACK)
			_attack()
		elif owner.ani.finished:
			owner.play_hold_frame("animation/flowmindtwojump", 2)


func _attack() -> void:
	phase = 1
	play("flowmindtwoattack1")
	set_attack("flowmindtwoattack1", prop(0, 181.0))
	owner.vel.z = minf(owner.vel.z, DIVE_VZ)
	owner.vel.y = 0.0


func on_frame(i: int, _f: Dictionary) -> void:
	# 太刀多段：主斩之后第 2、3 帧各再判定一次
	if phase == 1 and i >= 2 and i < 2 + int(sd(7, 2.0)):
		owner.reset_hits()
		set_attack("flowmindtwoattack3", prop(0, 181.0) * sd(13, 70.0) / 100.0)


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	if phase == 0 or phase == 3:
		_land()


func _land() -> void:
	phase = 2
	owner.cur_atk = null
	play("flowmindtwolanding", "none")


func on_ani_end() -> void:
	if phase == 1:
		if owner.is_airborne():
			owner.play_hold_frame("animation/flowmindtwoattack1", 4)
			owner.cur_atk = null
			phase = 3   # 空中下落，落地收招
		else:
			_land()
	elif phase == 2:
		finish()


func on_end(_interrupted: bool) -> void:
	auto_attack = false
