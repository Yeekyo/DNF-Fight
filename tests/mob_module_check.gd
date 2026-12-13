extends SceneTree
## 怪物引擎模块自检（死亡之塔二期）：godot --headless --fixed-fps 60 --path game -s res://tests/mob_module_check.gd
## 每个模块用一只代表怪物强制出招，检查模块效果：
##   throw 投掷哥布林 55002 / counter 班图女战士 55010 / hold 犬人哈多 50505 / dash 罪恶布法罗队长 55016 /
##   warp 犬使摩震 55012 / ready 罪恶布法罗队长 55016 / jump 墓地骷髅 55004；另测 auto_attacks、族脚本（咬住）。

var fails := 0
var fx_count := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	_auto_attacks()
	_throw()
	_counter()
	_hold()
	_dash_ready()
	_warp()
	_jump()
	_bite_family()
	print("MOB MODULE CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _world(mob_id, dist := 120.0, player_x := 400.0) -> Array:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 7
	root.add_child(w)
	var p := w.add_character("fighter_striker", 0, Vector3(player_x, 90, 0), 1)
	var m := DnfSummon.spawn_monster(w, mob_id, Vector3(player_x + dist, 90, 0), {"floor": 1, "facing": -1,
		"first_attack_delay_ms": 1e9})   # 不让 AI 自己出招，由测试强制
	w.fx.connect(func(_p, _a, _f, _o): fx_count += 1)
	return [w, p, m]


func _run(w: DnfWorld, ms: float, until := Callable()) -> void:
	var t := 0.0
	while t < ms:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if until.is_valid() and until.call():
			return


func _auto_attacks() -> void:
	print("auto_attacks")
	var r := _world(55010)
	var m: DnfSummon = r[2]
	check(m.attacks.size() == 5, "班图女战士攻击表 5 招（%d）" % m.attacks.size())
	var e0 := m.attack_entry(0)
	check(bool(e0.get("auto")) and float(e0.get("range_min")) == 31.0 and float(e0.get("range_x")) == 115.0,
		"第 0 招 LowKick：auto、射程 31~115")
	check(not bool(m.attack_entry(3).get("auto")), "第 3 招 IceBreath（use 0）不由 AI 主动使用")
	var r2 := _world(55001)
	var g: DnfSummon = r2[2]
	check(float(g.attack_entry(0).get("range_x", 0)) > 0.0, "哥布林射程 0 → 用动作攻击框伸展（%.0f）" % float(g.attack_entry(0).get("range_x", 0)))
	check(g.rate("move") < 1.0, "哥布林移速 400 / 850 → %.2f" % g.rate("move"))
	r[0].free()
	r2[0].free()


func _throw() -> void:
	print("throw（投掷哥布林）")
	var r := _world(55002, 200.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	var hp0 := p.hp
	m.use_attack(m.attack_entry(0), p)
	var f := {"seen": false}   # lambda 按值捕获局部变量，标志放字典里
	_run(w, 1500.0, func():
		for o in w.objects + w.ghosts:
			if String(o.rel).contains("throwstone"):
				f["seen"] = true
		return false)
	check(f["seen"], "生成投射物 throwstone")
	check(p.hp < hp0, "投射物命中（%d）" % int(hp0 - p.hp))
	w.free()


func _counter() -> void:
	print("counter（班图女战士）")
	var r := _world(55010, 60.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	for c in m.modules.get("counter", []):
		c["probability"] = [100]
	var info := DnfAttackInfo.new()
	info.power_fixed = 1.0
	w.apply_hit(p, m, info)
	check(m.state == DnfCharacter.State.ATTACK and m.cur_idx == 0, "受击立即反击第 0 招（state=%s idx=%d）" % [m.state_name(), m.cur_idx])
	w.free()


func _hold() -> void:
	print("hold（犬人哈多）")
	var r := _world(50505, 40.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	var hp0 := p.hp
	m.use_attack(m.attack_entry(2), p)
	var f := {"grabbed": false}
	_run(w, 4000.0, func():
		if p.state == DnfCharacter.State.GRABBED:
			f["grabbed"] = true
		return f["grabbed"] and p.state != DnfCharacter.State.GRABBED)
	check(f["grabbed"], "抓住目标")
	check(p.state != DnfCharacter.State.GRABBED and m.act.is_empty() or m.act.get("phase", "") == "release", "到时放开（%s）" % p.state_name())
	check(p.hp < hp0, "抓取期间造成伤害（%d）" % int(hp0 - p.hp))
	w.free()


func _dash_ready() -> void:
	print("dash + ready（罪恶布法罗队长）")
	var r := _world(55016, 260.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	var x0 := m.pos.x
	var phases := {}   # 字典是引用，lambda 内可写
	m.use_attack(m.attack_entry(1), p)
	_run(w, 4000.0, func():
		if not m.act.is_empty():
			phases[String(m.act.get("phase", ""))] = true
		return m.act.is_empty() and m.state == DnfCharacter.State.STAY)
	check(phases.has("ready") and phases.has("dash"), "蓄力 → 冲撞（%s）" % str(phases.keys()))
	check(absf(m.pos.x - x0) > 60.0, "冲撞位移 %.0f px" % absf(m.pos.x - x0))
	fx_count = 0
	m.state = DnfCharacter.State.STAY
	m.use_attack(m.attack_entry(2), p)
	check(fx_count > 0, "ready action：第 2 招开始时播放蓄力特效")
	w.free()


func _warp() -> void:
	print("warp（犬使摩震）")
	var r := _world(55012, 300.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	p.facing = 1   # 玩家面朝右（朝怪物），style 1 = 出现在玩家身后（左侧）
	var f := {"hidden": false}
	m.use_attack(m.attack_entry(4), p)
	_run(w, 4000.0, func():
		if m.alpha < 0.5:
			f["hidden"] = true
		return f["hidden"] and m.alpha >= 1.0)
	check(f["hidden"], "施法后隐身")
	check(m.pos.x < p.pos.x and absf(m.pos.x - p.pos.x) < 80.0, "出现在目标身后（怪物 x=%.0f 玩家 x=%.0f）" % [m.pos.x, p.pos.x])
	check(m.state == DnfCharacter.State.ATTACK and m.cur_idx == 0, "出现后接第 0 招")
	w.free()


func _jump() -> void:
	print("jump attack（墓地骷髅）")
	var r := _world(55004, 200.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	var f := {"top": 0.0}
	var x0 := m.pos.x
	m.use_attack(m.attack_entry(2), p)
	_run(w, 3000.0, func():
		f["top"] = maxf(f["top"], m.pos.z)
		return m.act.is_empty() and m.state == DnfCharacter.State.STAY)
	check(f["top"] > 40.0, "起跳高度 %.0f" % f["top"])
	check(absf(m.pos.x - x0) > 60.0 and m.pos.z <= 0.0 and m.state == DnfCharacter.State.STAY, "跳向目标并落地（位移 %.0f）" % absf(m.pos.x - x0))
	w.free()


func _bite_family() -> void:
	print("族脚本 · 咬住（丛林僵尸）")
	var r := _world(55003, 20.0)
	var w: DnfWorld = r[0]
	var p: DnfCharacter = r[1]
	var m: DnfSummon = r[2]
	check(m.behavior != null, "加载行为脚本 tower_zombiezombie.gd")
	var hp0 := p.hp
	m.use_attack(m.attack_entry(1), p)
	var f := {"grabbed": false}
	_run(w, 6000.0, func():
		if p.state == DnfCharacter.State.GRABBED:
			f["grabbed"] = true
		return f["grabbed"] and p.state != DnfCharacter.State.GRABBED)
	check(f["grabbed"], "TryBite 咬住")
	check(p.hp < hp0 and p.state != DnfCharacter.State.GRABBED, "咬几口后放开（伤害 %d）" % int(hp0 - p.hp))
	w.free()
