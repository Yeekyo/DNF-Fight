extends SceneTree
## 联机对战自检：godot --headless --path game -s res://tests/netplay_battle_check.gd
## 同进程两个 NetSession 走 127.0.0.1（真实 ENet + UDP），按键包经 NetLinkSim 注入丢包 / 抖动 / 断流；
## 双方各跑一个真实 DnfWorld，由 NetMatch（与对战界面同一份锁步驱动）推进，按键经 NetInputBits 编码后作用到角色。
## 验证：双方世界的 StateHash 逐帧一致；断流恢复后继续一致；认输 / 超时 / 不同步注入的结束原因与有效性正确。
## 时间用虚拟时钟（30 秒对局几秒跑完）。

const TICK := 1000.0 / 60.0
const MAP_FILE := "map/deadtower/tower_pvp.map"
var fails := 0
var _port := 48100


func _initialize() -> void:
	print("== netplay_battle_check")
	var pairs := [["swordman_weaponmaster", "mage_summoner"], ["mage_witch", "swordman_soulbender"], ["gunner_mechanic", "priest_avenger"]]
	_scenario("无损", pairs[0], {}, 1800)
	_scenario("丢包 20%", pairs[1], {"loss": 0.20}, 1800)
	_scenario("抖动 0~60ms", pairs[2], {"base": 2.0, "jitter": 60.0}, 1800)
	_scenario("断流 3 秒后恢复", pairs[0], {"outages": [[6000.0, 9000.0]]}, 1800, {"expect_outages": 1})
	_scenario("断流 20 秒 → 超时无效局", pairs[1], {"outages": [[5000.0, 25000.0]]}, 2400, {"expect_end": ["timeout", "timeout"], "valid": false})
	_scenario("加入方第 900 帧认输", pairs[2], {}, 1800, {"forfeit": [1, 900], "expect_end": ["quit_remote", "quit_local"], "valid": true})
	_scenario("注入不同步（第 600 帧改 HP）", pairs[0], {}, 1800, {"corrupt": [1, 600], "expect_end": ["desync", "desync"], "valid": false})
	print("NETPLAY BATTLE CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _fail(msg: String) -> void:
	fails += 1
	print("  FAIL ", msg)


func _slots(cid: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/quickslots/%s.json" % cid))
	return d.get("slots", []) if d is Dictionary else []


func _world(p1: String, p2: String, seed_value: int) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	w.set_physics_process(false)
	w.rng.seed = seed_value
	var m := DnfMap.load_map(ProjectSettings.globalize_path("res://assets_gen/pvf"), MAP_FILE)
	if m != null:
		w.set_map(m)
	var r: Rect2 = w.stage_rect
	w.add_character(p1, 0, Vector3(r.get_center().x - 120, r.get_center().y, 0), 1)
	w.add_character(p2, 1, Vector3(r.get_center().x + 120, r.get_center().y, 0), -1)
	return w


func _make_pair(sim: Dictionary) -> Array:
	_port += 1
	var a := NetSession.new()
	var b := NetSession.new()
	var i := 1
	for s in [a, b]:
		s.version = "test"
		s.fingerprint = "fp"
		var ls := NetLinkSim.new(i * 7919)
		i += 1
		ls.loss = float(sim.get("loss", 0.0))
		ls.base_ms = float(sim.get("base", 0.0))
		ls.jitter_ms = float(sim.get("jitter", 0.0))
		ls.outages = sim.get("outages", [])
		s.link_sim = ls
	a.host({"name": "A"}, _port)
	b.join("127.0.0.1", {"name": "B"}, _port)
	var real := 0
	while real < 3000 and not (a.state in [NetSession.State.LOBBY, NetSession.State.ENDED] and b.state in [NetSession.State.LOBBY, NetSession.State.ENDED]):
		a.poll(1.0 + real)
		b.poll(1.0 + real)
		OS.delay_msec(1)
		real += 1
	return [a, b]


## 测试按键（各方自己的 RNG，与世界 RNG 无关）：随机走位 / 普攻 / 跳 / Z / Space，每 45 帧按一个快捷栏格（1~12 轮流）。
func _bits(r: RandomNumberGenerator, f: int, held: Array) -> int:
	if r.randf() < 0.08:
		held[0] = r.randi() & 0xf & ~(3 if r.randf() < 0.3 else 0)
	var b: int = held[0]
	if r.randf() < 0.25: b |= NetInputBits.ATTACK
	if r.randf() < 0.03: b |= NetInputBits.JUMP
	if r.randf() < 0.03: b |= NetInputBits.SKILL
	if r.randf() < 0.01: b |= NetInputBits.BUFF
	if f % 45 == 0:
		b |= ((f / 45) % 12 + 1) << NetInputBits.SLOT_SHIFT
	return b


func _scenario(name: String, pair_cls: Array, sim: Dictionary, frames: int, opts := {}) -> void:
	var pr := _make_pair(sim)
	var a: NetSession = pr[0]
	var b: NetSession = pr[1]
	if a.state != NetSession.State.LOBBY or b.state != NetSession.State.LOBBY:
		_fail("%s 握手失败" % name)
		return
	var now := 10.0
	var probe_end := now + 2000.0
	while now < probe_end:
		now += 1.0
		a.poll(now)
		b.poll(now)
	a.start_match(4242, 0)
	var t0 := now
	while b.state != NetSession.State.PLAYING and now < t0 + 2000.0:
		now += 1.0
		a.poll(now)
		b.poll(now)
		OS.delay_usec(200)
	for s in [a, b]:
		var shifted: Array = []
		for o in s.link_sim.outages:
			shifted.append([float(o[0]) + now, float(o[1]) + now])
		s.link_sim.outages = shifted
	var slots := [_slots(pair_cls[0]), _slots(pair_cls[1])]
	var sides: Array = []
	for k in 2:
		var s: NetSession = a if k == 0 else b
		var w := _world(pair_cls[0], pair_cls[1], s.match_seed)
		var r := RandomNumberGenerator.new()
		r.seed = 99 if k == 0 else 777
		sides.append({"s": s, "m": NetMatch.new(s, k), "w": w, "r": r, "held": [0], "hash": [], "next": now})
	var end_ms := now + float(frames) * TICK * 5.0
	while now < end_ms:
		now += 1.0
		for k in 2:
			var sd: Dictionary = sides[k]
			var s: NetSession = sd["s"]
			s.poll(now)
			if now < sd["next"]:
				continue
			sd["next"] += TICK
			if s.state == NetSession.State.ENDED or sd["m"].frame >= frames:
				continue
			var m: NetMatch = sd["m"]
			if opts.has("forfeit") and k == opts["forfeit"][0] and m.frame >= opts["forfeit"][1]:
				s.forfeit(now, m.frame)
				continue
			var w: DnfWorld = sd["w"]
			var rr: RandomNumberGenerator = sd["r"]
			var held: Array = sd["held"]
			var hashes: Array = sd["hash"]
			var kk := k
			m.tick(now, func(): return _bits(rr, m.frame, held),
				func(p1: int, p2: int) -> void:
					NetInputBits.apply(w.chars[0], p1, slots[0])
					NetInputBits.apply(w.chars[1], p2, slots[1])
					w.step(DnfConst.TICK_MS)
					if opts.has("corrupt") and kk == opts["corrupt"][0] and m.frame == opts["corrupt"][1]:
						w.chars[0].hp -= 1.0
					hashes.append(StateHash.total(w)),
				func(): return StateHash.total(w))
		var fa: int = sides[0]["m"].frame
		var fb: int = sides[1]["m"].frame
		if fa >= frames and fb >= frames:
			break
		if a.state == NetSession.State.ENDED and b.state == NetSession.State.ENDED:
			break
	# 结果
	var ha: Array = sides[0]["hash"]
	var hb: Array = sides[1]["hash"]
	var n := mini(ha.size(), hb.size())
	var first_bad := -1
	for f in n:
		if ha[f] != hb[f]:
			first_bad = f
			break
	var hp := []
	for c in sides[0]["w"].chars:
		hp.append("%.0f%%" % (c.hp / maxf(1.0, c.hp_max) * 100.0))
	print("  %-28s %s vs %s  延迟 %d 帧  帧 %d/%d  等待 %.1f%%/%.1f%%  断流 %d  首个不一致帧 %d  HP %s  结束 %s/%s" % [
		name, pair_cls[0], pair_cls[1], a.stats()["delay"], ha.size(), hb.size(), a.wait_ratio() * 100.0, b.wait_ratio() * 100.0,
		a.outage_count, first_bad, " / ".join(hp), a.end_reason if a.state == NetSession.State.ENDED else "-", b.end_reason if b.state == NetSession.State.ENDED else "-"])
	if opts.has("corrupt"):
		if first_bad < 0 or first_bad < int(opts["corrupt"][1]):
			_fail("%s 注入后应在第 %d 帧起不一致（实际 %d）" % [name, opts["corrupt"][1], first_bad])
	elif first_bad >= 0:
		_fail("%s 双方世界在第 %d 帧不一致" % [name, first_bad])
	if opts.has("expect_end"):
		var exp: Array = opts["expect_end"]
		for k in 2:
			var s: NetSession = a if k == 0 else b
			if s.state != NetSession.State.ENDED or s.end_reason != exp[k]:
				_fail("%s %s 期望结束 %s，实际 %s/%s" % [name, "房主" if k == 0 else "加入方", exp[k], s.STATE_NAMES[s.state], s.end_reason])
			elif s.end_valid() != bool(opts["valid"]):
				_fail("%s %s 有效局判定错误" % [name, "房主" if k == 0 else "加入方"])
		if opts.has("forfeit") and a.local_won() != true:
			_fail("%s 对方认输时房主应判胜" % name)
	else:
		if ha.size() < frames or hb.size() < frames:
			_fail("%s 没跑完 %d 帧（%d/%d）" % [name, frames, ha.size(), hb.size()])
		if opts.has("expect_outages") and a.outage_count != int(opts["expect_outages"]):
			_fail("%s 期望断流 %d 次，实际 %d" % [name, opts["expect_outages"], a.outage_count])
	for sd in sides:
		sd["w"].free()
	a.close()
	b.close()
