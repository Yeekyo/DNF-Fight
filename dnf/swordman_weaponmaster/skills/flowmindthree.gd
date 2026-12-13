extends DnfSkill
## 109 流心 : 升  指令：([流心]动作中) Z    决斗场 Lv15  CD = lv(1) = 7926ms  MP 139.28
## 数值：prop(0) = lv(0) 普通攻击力 171%（物理）
##       光剑/太刀多段次数 = sd(5) = 2 次；钝器/短剑/巨剑打浮空增伤 sd(7) 太刀不用。
## [static data] [180, 350, 45, 1, 0, 2, 1, 120, 60, 220]：sd(1)=350 作为上挑浮空力、sd(7)=120 作为多段间隔 ms（估）
## ani：flowmindthreeready（160ms）→ flowmindthreeattack（第 0 帧 10000ms 保持帧带攻击框 = 上升中的上挑，之后 2 帧收势）
## atk：attackinfo/flowmindthreeattack（击倒，无视重量；atk 不含浮空力 → 用 sd(1)）
## 行为：流心中按 Z，原地向上跃起同时上挑；上升期间保持攻击帧（太刀 2 段），开始下落后收势，空中结束转为下落。
## 估：RISE_VZ、浮空力解释。

const RISE_VZ := 640.0   # 估：跃起竖直速度


func setup() -> void:
	usable_states = []


func trigger_priority() -> int:
	return 150


func cool_ms() -> float:
	return lv(1, 7926.0)


func extra_condition() -> bool:
	var fm = owner.cur_skill
	return fm != null and fm.key == "flowmind" and fm.in_stance()


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.SKILL):
		inp.consume(DnfInput.Key.SKILL)
		return true
	return false


func on_start() -> void:
	phase = 0
	owner.vel = Vector3.ZERO
	play("flowmindthreeready")


func _rise() -> void:
	phase = 1
	vars["hits"] = 1
	vars["rise_t"] = t_ms
	play("flowmindthreeattack")
	_set_atk()
	owner.vel = Vector3(0, 0, RISE_VZ)
	owner.pos.z = maxf(owner.pos.z, 0.01)


func _set_atk() -> void:
	var a := set_attack("flowmindthreeattack", prop(0, 171.0))
	a.knock(a.push_aside, sd(1, 350.0))


func on_update(_dt: float) -> void:
	if phase != 1:
		return
	var n := int(sd(5, 2.0))
	if int(vars["hits"]) < n and t_ms - float(vars["rise_t"]) >= sd(7, 120.0) * int(vars["hits"]):
		vars["hits"] = int(vars["hits"]) + 1
		owner.reset_hits()
		_set_atk()
	if owner.vel.z <= 0.0 and owner.ani.index == 0:
		owner.cur_atk = null
		owner.ani.set_frame(1)


func on_ani_end() -> void:
	if phase == 0:
		_rise()
	else:
		finish()


func on_landed() -> void:
	if phase == 1:
		owner.vel = Vector3.ZERO
		finish()
