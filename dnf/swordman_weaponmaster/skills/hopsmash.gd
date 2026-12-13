extends DnfSkill
## 65 崩山击  指令：→↓ + Z    决斗场 Lv6  CD 8s
## 数值：prop(0) = lv(0) 物理攻击力 40%（每段）
##       多段攻击次数 prop(1)~prop(2) = sd(8)~sd(9) = 2~3 次（type 为正 → 取 [static data]）
##       冲击波/出血（lv(1..7)）只在学了[血气旺盛]时出现（狂战士），剑魂没有 → po/hopsmashsub 未用。
## [static data] sd(0)=30 / sd(1)=200 / sd(3)=200：推测为跳跃前冲距离与高度（估，见常量）
## ani：hopsmash（7 帧：0 下蹲、1 起跳、2 起霸体（[DAMAGE TYPE] 1）、3~5 砸地攻击框、6 收招）
##      hopsmashready（单帧 400ms）未用。
## atk：hopsmash（多段，推 30 浮空 30）、hopsmashfinal（最后一击：击倒，damage bonus +40%，pvp 浮空 250）
## 行为：向前低跃（帧 1 上升保持，下落时转帧 2），落地进入砸地帧：前 N-1 段 hopsmash，最后一段 hopsmashfinal。
## 估：HOP_VX / HOP_VZ、多段间隔。

const HOP_VX := 130.0   # 估：前跃横向速度（落点约前方 75px）
const HOP_VZ := 520.0   # 估：前跃竖直初速（高约 75px）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	vars["hits"] = 0
	play("hopsmash")


func _hits_total() -> int:
	return int(sd(9, 3.0))   # 决斗场取上限 3 段（估）


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1 and phase == 0:
		phase = 1
		owner.vel = Vector3(HOP_VX * owner.facing, 0, HOP_VZ)
		owner.pos.z = maxf(owner.pos.z, 0.01)
	elif i == 4 and phase == 2:
		_smash_hit(true)   # 帧 4（[SET FLAG] 65534）：最后一击


func on_update(_dt: float) -> void:
	var a: DnfAni = owner.ani
	if phase == 1:
		# 上升中停在帧 1，下落时进帧 2；落地前停在帧 2
		if a.index == 1 and owner.vel.z > 0.0:
			a.hold()
		elif a.index == 2:
			a.hold()
	elif phase == 2 and a.index == 3:
		# 落地后多段：帧 3（180ms）内平均分配前 N-1 段
		var n := _hits_total() - 1
		var step := a.delay_of(3) / float(maxi(1, n))
		var k := int(a.t_ms / step) + 1
		if k > int(vars["hits"]) and k <= n:
			_smash_hit(false)


func _smash_hit(final: bool) -> void:
	vars["hits"] = int(vars["hits"]) + 1
	owner.reset_hits()
	if final:
		var a := set_attack("hopsmashfinal")
		a.power(prop(0, 40.0) * (100.0 + a.damage_bonus) / 100.0)
	else:
		set_attack("hopsmash", prop(0, 40.0))


func on_landed() -> void:
	owner.vel = Vector3.ZERO
	phase = 2
	owner.ani.set_frame(3)
	vars["hits"] = 0
	_smash_hit(false)


func on_ani_end() -> void:
	if owner.is_airborne():
		return
	finish()
