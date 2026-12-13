extends SceneTree
## 联机网络层自检：godot --headless --path game -s res://tests/netplay_check.gd
## 同进程两个 NetSession 走 127.0.0.1（真实 ENet + UDP 套接字），按键包经 NetLinkSim 注入丢包 / 抖动 / 断流，
## 时间用虚拟时钟（对局 30 秒几秒跑完）。“模拟”用双方按键的累积哈希代替战斗，验证：
##   双方每帧拿到的按键完全一致、不缺帧；等待比例；断流恢复 / 超时 / 累计规则；认输；版本不一致被拒。

const TICK := 1000.0 / 60.0
var fails := 0
var _port := 47900


func _initialize() -> void:
	print("== netplay_check")
	_scenario("无损", {}, 1800)
	_scenario("丢包 10%", {"loss": 0.10}, 1800)
	_scenario("丢包 30%", {"loss": 0.30}, 1800)
	for j in [0.0, 25.0, 50.0, 100.0]:
		_scenario("抖动 0~%dms（基础 2ms）" % int(j), {"base": 2.0, "jitter": j}, 1800)
	_scenario("断流 3 秒后恢复", {"outages": [[5000.0, 8000.0]]}, 1800, {"expect_state": NetSession.State.PLAYING, "expect_outages": 1})
	_scenario("断流 20 秒 → 超时无效局", {"outages": [[5000.0, 25000.0]]}, 2400, {"expect_end": "timeout"})
	_scenario("断流 5 次 → 无效局", {"outages": [[3000.0, 4500.0], [8000.0, 9500.0], [13000.0, 14500.0], [18000.0, 19500.0], [23000.0, 24500.0]]}, 1800, {"expect_end": "outage_count"})
	_scenario("累计断流超 60 秒 → 无效局", {"outages": [[2000.0, 15000.0], [17000.0, 30000.0], [32000.0, 45000.0], [47000.0, 60000.0], [62000.0, 75000.0]]}, 5000, {"expect_end": "outage_total", "cfg": {"outage_max_count": 10}})
	_forfeit_case()
	_version_case()
	print("NETPLAY CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _fail(msg: String) -> void:
	fails += 1
	print("  FAIL ", msg)


func _make_pair(sim: Dictionary, cfg_over := {}, fp_b := "fp") -> Array:
	_port += 1
	var a := NetSession.new()
	var b := NetSession.new()
	for s in [a, b]:
		s.version = "test"
		for k in cfg_over:
			s.cfg[k] = cfg_over[k]
	a.fingerprint = "fp"
	b.fingerprint = fp_b
	var seed_i := 1
	for s in [a, b]:
		var ls := NetLinkSim.new(seed_i * 7919)
		seed_i += 1
		ls.loss = float(sim.get("loss", 0.0))
		ls.base_ms = float(sim.get("base", 0.0))
		ls.jitter_ms = float(sim.get("jitter", 0.0))
		ls.outages = sim.get("outages", [])
		s.link_sim = ls
	a.host({"name": "A"}, _port)
	b.join("127.0.0.1", {"name": "B"}, _port)
	# 握手走真实 ENet，用真实时间等（本机回环几毫秒）
	var real := 0
	while real < 3000 and not (a.state in [NetSession.State.LOBBY, NetSession.State.ENDED] and b.state in [NetSession.State.LOBBY, NetSession.State.ENDED]):
		a.poll(1.0 + real)
		b.poll(1.0 + real)
		OS.delay_msec(1)
		real += 1
	return [a, b]


## 一局：房间阶段先测 2 秒 RTT（经模拟层），房主按 RTT 定延迟开局，跑 frames 帧。
func _scenario(name: String, sim: Dictionary, frames: int, opts := {}) -> void:
	var pair := _make_pair(sim, opts.get("cfg", {}))
	var a: NetSession = pair[0]
	var b: NetSession = pair[1]
	if a.state != NetSession.State.LOBBY or b.state != NetSession.State.LOBBY:
		_fail("%s 握手失败 a=%s b=%s" % [name, a.STATE_NAMES[a.state], b.STATE_NAMES[b.state]])
		return
	var now := 10.0
	var probe_end := now + 2000.0
	var ls_offset := now   # 模拟层断流时间按“开局后”计
	while now < probe_end:
		now += 1.0
		a.poll(now)
		b.poll(now)
	a.start_match(12345, 0)
	var t0 := now
	while b.state != NetSession.State.PLAYING and now < t0 + 2000.0:
		now += 1.0
		a.poll(now)
		b.poll(now)
		OS.delay_usec(200)
	for s in [a, b]:   # 断流时段相对开局
		var shifted: Array = []
		for o in s.link_sim.outages:
			shifted.append([float(o[0]) + now, float(o[1]) + now])
		s.link_sim.outages = shifted
	var sides := [_side(a, true), _side(b, false)]
	var next_tick := [now, now]
	var end_ms := now + float(frames) * TICK * 4.0   # 留足等待时间
	while now < end_ms:
		now += 1.0
		for i in 2:
			var s: NetSession = sides[i]["s"]
			s.poll(now)
			if now >= next_tick[i]:
				next_tick[i] += TICK
				_tick(sides[i], TICK)
		if sides[0]["frame"] >= frames and sides[1]["frame"] >= frames:
			break
		if a.state == NetSession.State.ENDED and b.state == NetSession.State.ENDED:
			break
	# 结果
	var fa: int = sides[0]["frame"]
	var fb: int = sides[1]["frame"]
	var n := mini(fa, fb)
	var mism := 0
	for f in n:
		if sides[0]["got"][f] != [sides[1]["got"][f][1], sides[1]["got"][f][0]]:
			mism += 1
	var st := a.stats()
	print("  %-26s 延迟 %d 帧  RTT %.0f/%.0fms  帧 %d/%d  等待 %.1f%%/%.1f%%  丢包(入/出) %.0f%%/%.0f%%  断流 %d 次  状态 %s/%s %s" % [
		name, st["delay"], st["rtt"], st["rtt_p95"], fa, fb, a.wait_ratio() * 100.0, b.wait_ratio() * 100.0,
		a.in_loss * 100.0, a.out_loss * 100.0, a.outage_count, a.STATE_NAMES[a.state], b.STATE_NAMES[b.state], a.end_reason])
	if mism > 0:
		_fail("%s 双方按键不一致 %d 帧" % [name, mism])
	if a.state == NetSession.State.ENDED and a.end_reason == "desync":
		_fail("%s 校验不同步 @%d" % [name, a.desync_frame])
	if opts.has("expect_end"):
		for s in [a, b]:
			if s.state != NetSession.State.ENDED or s.end_reason != opts["expect_end"]:
				_fail("%s 期望结束原因 %s，实际 %s/%s" % [name, opts["expect_end"], s.STATE_NAMES[s.state], s.end_reason])
			elif s.end_valid():
				_fail("%s 应为无效局" % name)
	else:
		if fa < frames or fb < frames:
			_fail("%s 没跑完 %d 帧（%d/%d）" % [name, frames, fa, fb])
		if opts.has("expect_state") and (a.state != opts["expect_state"] or b.state != opts["expect_state"]):
			_fail("%s 期望状态 %s" % [name, a.STATE_NAMES[opts["expect_state"]]])
		if opts.has("expect_outages") and a.outage_count != opts["expect_outages"]:
			_fail("%s 期望断流 %d 次，实际 %d" % [name, opts["expect_outages"], a.outage_count])
	a.close()
	b.close()


func _side(s: NetSession, host: bool) -> Dictionary:
	return {"s": s, "host": host, "frame": 0, "sampled": -1, "got": [], "sum": 0, "rng": _rng(host)}


func _rng(host: bool) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 99 if host else 777
	return r


## 一个游戏帧：采样本地按键（每个模拟帧采一次）→ 时钟对齐 → 能推进就推进，否则记等待。
func _tick(side: Dictionary, dt: float) -> void:
	var s: NetSession = side["s"]
	if s.state == NetSession.State.ENDED:
		return
	var f: int = side["frame"]
	if side["sampled"] < f:
		side["sampled"] = f
		s.push_local(f, (side["rng"] as RandomNumberGenerator).randi() & 0xffff)
	if s.clock_should_skip():
		return
	var r := s.try_frame(f)
	if not r["ok"]:
		if r.get("reason", "") == "wait":
			s.note_wait(dt)
		return
	side["got"].append([r["local"], r["remote"]])
	var h: int = r["local"] if side["host"] else r["remote"]
	var g: int = r["remote"] if side["host"] else r["local"]
	side["sum"] = hash([side["sum"], h, g])
	side["frame"] = f + 1
	s.submit_checksum(f, side["sum"])


func _forfeit_case() -> void:
	var pair := _make_pair({})
	var a: NetSession = pair[0]
	var b: NetSession = pair[1]
	var now := 10.0
	a.start_match(1, 2)
	for i in 300:
		now += 1.0
		a.poll(now)
		b.poll(now)
		OS.delay_usec(100)
	a.forfeit(now, 50)
	for i in 300:
		now += 1.0
		a.poll(now)
		b.poll(now)
		OS.delay_usec(100)
	print("  %-26s A=%s/%s 胜=%s  B=%s/%s 胜=%s" % ["认输", a.STATE_NAMES[a.state], a.end_reason, str(a.local_won()), b.STATE_NAMES[b.state], b.end_reason, str(b.local_won())])
	if a.end_reason != "quit_local" or b.end_reason != "quit_remote" or a.local_won() != false or b.local_won() != true or not b.end_valid():
		_fail("认输结果不对")
	a.close()
	b.close()


func _version_case() -> void:
	var pair := _make_pair({}, {}, "other")
	var a: NetSession = pair[0]
	var b: NetSession = pair[1]
	var now := 10.0
	for i in 300:
		now += 1.0
		a.poll(now)
		b.poll(now)
		OS.delay_usec(200)
	print("  %-26s A=%s/%s  B=%s/%s" % ["版本不一致", a.STATE_NAMES[a.state], a.end_reason, b.STATE_NAMES[b.state], b.end_reason])
	if a.end_reason != "version" or b.end_reason != "version":
		_fail("版本不一致应被拒绝")
	a.close()
	b.close()
