extends DnfSkill
## 107 流心 : 刺  指令：([流心] 动作中) X    决斗场 Lv15  CD = lv(1) = 4006ms（[cooltime level info] 1）  MP 80.72
## 数值：prop(0) = lv(0) 普通攻击力 83%（物理）
##       太刀/光剑多段次数 = sd(5)×2 = 4 次；多段攻击力（与基本攻击力成正比）= sd(6) = 70%
##       （level property 中类型为正数的项取 [static data]）
##       钝器眩晕（lv(2)/lv(3)）、巨剑/短剑追加捶击（lv(8)…，flowmindoneadd）与太刀无关，未用；
##       对异常状态敌人增伤 sd(12) 未实现（内核无异常状态）。
## [static data] sd(11)=650 突刺初速 px/s、sd(10)=-1500 减速度 px/s²（按此解释，估）
## ani：flowmindone（第 3~7 帧攻击框，80ms/帧）  atk：attackinfo/flowmindone（硬直 ×1.3）
## 行为：流心架势中按 X，起手 3 帧后向前高速突刺，刺中即停下（估）；太刀第 1 段 100%，之后每帧再判定一次（70%），共 4 段。

func setup() -> void:
	usable_states = []   # 只能从流心架势派生


func trigger_priority() -> int:
	return 150


func cool_ms() -> float:
	return lv(1, 4006.0)


func extra_condition() -> bool:
	var fm = owner.cur_skill
	return fm != null and fm.key == "flowmind" and fm.in_stance()


func want_trigger(inp: DnfInput) -> bool:
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		return true
	return false


func _hits() -> int:
	return int(sd(5, 2.0) * 2.0)


func on_start() -> void:
	play("flowmindone")
	set_attack("flowmindone", prop(0, 83.0) * _short_bonus())
	owner.vel = Vector3.ZERO


func on_update(dt: float) -> void:
	# 起手 3 帧原地蓄势，出刺（第一个攻击帧）时开始突进
	if owner.ani.index < owner.ani.first_atk_frame() or vars.get("stopped", false):
		owner.vel.x = 0.0
		return
	if not vars.get("dashed", false):
		vars["dashed"] = true
		move_forward(sd(11, 650.0))
		return
	var v := maxf(0.0, absf(owner.vel.x) + sd(10, -1500.0) * dt / 1000.0)
	owner.vel.x = v * owner.facing


func on_hit(_t, _info: DnfAttackInfo, _dmg: int) -> void:
	vars["stopped"] = true   # 刺中后停在原地连续判定（估）
	owner.vel.x = 0.0


func on_frame(i: int, _f: Dictionary) -> void:
	var first: int = owner.ani.first_atk_frame()
	if i > first and i < first + _hits():
		owner.reset_hits()
		set_attack("flowmindone", prop(0, 83.0) * sd(6, 70.0) / 100.0 * _short_bonus())
	elif i >= first + _hits():
		owner.cur_atk = null


## 短剑精通：[流心：刺]攻击力 +prop(6)%。
func _short_bonus() -> float:
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	return 1.0 + sm.prop(6, 5.0) / 100.0 if sm != null else 1.0


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
