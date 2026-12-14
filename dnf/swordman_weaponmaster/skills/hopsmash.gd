extends DnfSkill
## 65 崩山击  指令：→↓ + Z    决斗场 Lv6  CD 8s
## 数值：prop(0) = lv(0) 物理攻击力 40%（每段）
##       多段攻击次数 prop(1)~prop(2) = sd(8)~sd(9) = 2~3 次（type 为正 → 取 [static data]）
##       已学[血气旺盛]（狂战士 bloodyvigorous，等级 ≥ 1）时落地砸出冲击波 po/hopsmashsub 并使敌人出血（剑魂没有该技能 → 不出现）：
##         prop(3) = lv(1) 冲击波物理攻击力（类型 -2 固定伤害，走固定伤害通道）
##         prop(4) = lv(2)×0.1 出血几率 %   prop(5) = lv(3) 出血 Lv   prop(6) = lv(4)×0.001 出血持续秒   prop(7) = lv(5) 出血攻击力
##         prop(8)~prop(9) = lv(6)~lv(7) 冲击波范围 px（狂战士 Lv25：89 / 95.8% / Lv60 / 10s / 70 / 271~406px）
##       冲击波范围随“施放时指令键按放间隔”在 prop(8)~prop(9) 之间变化（估：间隔 = 指令首键 → 技能键的时长，
##         0~RANGE_SPAN_MS 线性对应最小~最大，越慢越大；快捷栏释放没有指令 → 最小）。范围按冲击波判定框最大宽度 WAVE_W 换算缩放（估：范围 = 判定框全宽）。
##       出血只由冲击波命中触发（估）。“跳跃距离随间隔变化”未做（数据里看不出对应列）。
## [static data] sd(0)=30 / sd(1)=200 / sd(3)=200：推测为跳跃前冲距离与高度（估，见常量）
## ani：hopsmash（7 帧：0 下蹲、1 起跳、2 起霸体（[DAMAGE TYPE] 1）、3~5 砸地攻击框、6 收招）
##      hopsmashready（单帧 400ms）未用。
## atk：hopsmash（多段，推 30 浮空 30）、hopsmashfinal（最后一击：击倒，damage bonus +40%，pvp 浮空 250）
## 行为：向前低跃（帧 1 上升保持，下落时转帧 2），落地进入砸地帧：前 N-1 段 hopsmash，最后一段 hopsmashfinal。
## 估：HOP_VX / HOP_VZ、多段间隔。

const HOP_VX := 130.0   # 估：前跃横向速度（落点约前方 75px）
const HOP_VZ := 520.0   # 估：前跃竖直初速（高约 75px）
const WAVE_X := 90.0          # 估：冲击波中心在身前（砸地武器攻击框 x 37~145 中点，smash 特效同处）
const WAVE_W := 292.0         # hopsmashsubfront1 帧 3 判定框全宽（原大）
const RANGE_SPAN_MS := 500.0  # 估：按放间隔上限（取 [dungeon] [static data] sd(10)=500；决斗场 sd(10)=0）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	vars["hits"] = 0
	vars["wave_r"] = _cmd_interval_ratio()
	play("hopsmash")


## 施放指令的按放间隔 → 0~1（估）。取最近被消耗的技能键按下时刻与其前一个方向键（→ 指令首键）之间的时长。
func _cmd_interval_ratio() -> float:
	var h: Array = owner.inp.history
	var t_skill := -1.0
	for i in range(h.size() - 1, -1, -1):
		var e: Dictionary = h[i]
		if int(e["key"]) == DnfInput.Key.SKILL and bool(e["used"]):
			t_skill = float(e["t"])
			# 往前找指令首键 →（绝对方向 = 朝向）：中间是 ↓
			var fwd := DnfInput.Key.RIGHT if owner.facing >= 0 else DnfInput.Key.LEFT
			for j in range(i - 1, -1, -1):
				var e2: Dictionary = h[j]
				if t_skill - float(e2["t"]) > DnfConst.CMD_TOTAL_MS:
					break
				if int(e2["key"]) == fwd:
					return clampf((t_skill - float(e2["t"])) / RANGE_SPAN_MS, 0.0, 1.0)
			break
	return 0.0


## 已学[血气旺盛]（狂战士）。
func _vigorous() -> bool:
	var bv: DnfSkill = owner.skill("bloodyvigorous")
	return bv != null and bv.level >= 1


## 落地砸出冲击波（只在已学血气旺盛时）：固定伤害 prop(3)，命中按 prop(4)% 出血。
func _shockwave() -> void:
	if not _vigorous():
		return
	var range_px := lerpf(prop(8, 200.0), prop(9, 300.0), float(vars.get("wave_r", 0.0)))
	var p := spawn("po/hopsmashsub", Vector3(WAVE_X, 0, 0), {"pct": 0.0, "fixed": prop(3, 23.0),
		"on_hit": func(_o, t, _d): try_status(t, prop(4, 20.0), "bleeding", prop(6, 10.0) * 1000.0,
			{"dmg": prop(7, 18.0), "level": prop(5, 12.0)})})
	p.scale_boxes(range_px / WAVE_W)   # 等比缩放（判定框与画面）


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
	_shockwave()


func on_ani_end() -> void:
	if owner.is_airborne():
		return
	finish()
