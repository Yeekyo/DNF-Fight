extends SceneTree
## 冒烟测试：godot --headless --path game -s res://tests/dnf/smoke_dnf.gd -- [职业id ...]
## 对每个职业：
##   1) 基础动作：走、跑、跳、跳攻、普攻连段、跑攻能正常进出；
##   2) 每个主动技能：在木桩面前强制释放，最多跑 8 秒，记录是否命中、是否正常结束；
##   3) 有 [command] 的技能：模拟按键序列，检查是否触发了该技能。
## 输出每个技能一行，最后 SMOKE OK / SMOKE FAIL。

const CLASSES := ["swordman_weaponmaster", "fighter_striker", "gunner_ranger", "mage_elementalist"]
const K := DnfInput.Key

var fails := 0
var weapon := ""   # 本轮测试的武器类型（空 = 职业默认）


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var list: Array = args if not args.is_empty() else CLASSES
	for arg in list:   # 职业 或 职业@武器类型（鬼剑士：sswd / katana / lswd / club / beamswd）
		var parts := String(arg).split("@")
		weapon = parts[1] if parts.size() > 1 else ""
		_test_class(parts[0])
	print("SMOKE %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _new_world(cid: String) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	var p1 := w.add_character(cid, 0, Vector3(500, 90, 0), 1, {"weapon": weapon})
	var p2 := w.add_character(cid, 1, Vector3(570, 90, 0), -1, {"weapon": weapon})
	p1.name = "P1"
	p2.name = "P2"
	return w


func _run(w: DnfWorld, ms: float, until: Callable = Callable()) -> void:
	var t := 0.0
	while t < ms:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if until.is_valid() and until.call():
			return


func _fail(msg: String) -> void:
	fails += 1
	print("  FAIL ", msg)


func _test_class(cid: String) -> void:
	print("== ", cid, ("  武器 " + weapon) if weapon != "" else "")
	_test_basics(cid)
	var w := _new_world(cid)
	var p1: DnfCharacter = w.chars[0]
	var ids := p1.skills.keys()
	ids.sort()
	w.free()
	for id in ids:
		_test_skill(cid, id)
	for id in ids:
		_test_command(cid, id)


func _test_basics(cid: String) -> void:
	var w := _new_world(cid)
	var p1: DnfCharacter = w.chars[0]
	var p2: DnfCharacter = w.chars[1]
	# walk
	p1.inp.press(K.RIGHT)
	_run(w, 200)
	if p1.state != DnfCharacter.State.MOVE:
		_fail("%s walk state=%s" % [cid, p1.state_name()])
	p1.inp.release(K.RIGHT)
	_run(w, 100)
	# basic attack chain
	p1.pos = Vector3(500, 90, 0)
	p2.pos = Vector3(560, 90, 0)
	w.log_hits = true
	for i in 8:
		p1.inp.tap(K.ATTACK)
		_run(w, 150)
	_run(w, 1500, func(): return p1.state == DnfCharacter.State.STAY)
	var basic_hits := w.hit_log.size()
	print("  basic: attack motions=%d hits=%d p1=%s" % [p1.motion_count("attack"), basic_hits, p1.state_name()])
	if p1.state != DnfCharacter.State.STAY:
		_fail("%s basic attack did not return to STAY (%s)" % [cid, p1.state_name()])
	_run(w, 3000, func(): return p2.state == DnfCharacter.State.STAY)
	# jump + jump attack
	p1.inp.tap(K.JUMP)
	_run(w, 200)
	if p1.state != DnfCharacter.State.JUMP:
		_fail("%s jump state=%s" % [cid, p1.state_name()])
	p1.inp.tap(K.ATTACK)
	_run(w, 3000, func(): return p1.state == DnfCharacter.State.STAY)
	if p1.state != DnfCharacter.State.STAY:
		_fail("%s jump did not land (%s z=%.1f)" % [cid, p1.state_name(), p1.pos.z])
	# dash + dash attack
	p1.inp.tap(K.RIGHT)
	_run(w, 50)
	p1.inp.press(K.RIGHT)
	_run(w, 100)
	if p1.state != DnfCharacter.State.DASH:
		_fail("%s dash state=%s" % [cid, p1.state_name()])
	p1.inp.tap(K.ATTACK)
	_run(w, 50)
	p1.inp.release(K.RIGHT)
	_run(w, 3000, func(): return p1.state == DnfCharacter.State.STAY)
	if p1.state != DnfCharacter.State.STAY:
		_fail("%s dash attack did not end (%s)" % [cid, p1.state_name()])
	w.free()


func _test_skill(cid: String, id: int) -> void:
	var w := _new_world(cid)
	var p1: DnfCharacter = w.chars[0]
	var p2: DnfCharacter = w.chars[1]
	var s: DnfSkill = p1.skills[id]
	if s.is_passive():
		w.free()
		return
	w.log_hits = true
	var pre: Callable = s.get("smoke_prepare") if s.has_method("smoke_prepare") else Callable()
	if s.has_method("smoke_prepare"):
		s.smoke_prepare(p2)  # 技能可提供测试前置（如先进入流心、先跳起、先倒地）
	var ok := p1.cast(id, true)
	var t := 0.0
	var ended := false
	while t < 8000.0:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if p1.cur_skill != s and p1.state != DnfCharacter.State.SKILL:
			ended = true
			break
	var hits := 0
	var dmg := 0
	for h in w.hit_log:
		if h["att"] == cid and h["src"] == s.key or h["src"] in s.vars.get("_sources", []):
			hits += 1
			dmg += int(h["dmg"])
	var any_hits := w.hit_log.size()
	var scripted := ResourceLoader.exists("res://dnf/%s/skills/%s.gd" % [cid, s.key]) or ResourceLoader.exists("res://dnf/common/skills/%s.gd" % s.key)
	print("  [%3d] %-22s %-14s script=%s start=%s end=%s t=%5dms hits=%d(any %d) dmg=%d p2=%s" % [
		id, s.key, s.data.get("name", ""), "Y" if scripted else "-", ok, ended, int(t), hits, any_hits, dmg, p2.state_name()])
	if not ended:
		_fail("%s %s did not end within 8s (state=%s)" % [cid, s.key, p1.state_name()])
	w.free()


func _test_command(cid: String, id: int) -> void:
	var w := _new_world(cid)
	var p1: DnfCharacter = w.chars[0]
	var s: DnfSkill = p1.skills[id]
	if s.is_passive() or s.steps.is_empty() or not s.has_method("smoke_command_ok") and not s.usable_states.has(DnfCharacter.State.STAY):
		w.free()
		return
	for k in p1.skills:
		p1.skills[k].cooldown_ms = 0.0
	if not s.extra_condition():   # 施放条件当前不满足（如死亡抗拒要求 HP 极低）：指令会被别的技能接走，属正常，跳过
		w.free()
		return
	var started := []
	p1.skill_started.connect(func(x): started.append(x.key))
	_run(w, 50)
	for si in s.steps.size():
		var step_keys: Array = s.steps[si]
		var last := si == s.steps.size() - 1
		for k in step_keys:
			var ak: int = p1.inp._abs(k, p1.facing)
			if last and step_keys.size() > 1 and not k in DnfInput.BUTTONS:
				p1.inp.press(ak)  # "&"：按住方向
			else:
				p1.inp.tap(ak)
		w.step(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
	_run(w, 50)
	var ok := s.key in started
	if not ok:
		print("  CMD  [%3d] %-22s %s -> started %s" % [id, s.key, s.data.get("command_explain", ""), started])
		_fail("%s command for %s" % [cid, s.key])
	w.free()
