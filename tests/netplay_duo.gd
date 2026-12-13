extends SceneTree
## “两台机器”的近似测试：本机开两个独立 Godot 进程（一个房主、一个加入），真实时间、真实套接字，
## 各自跑 DnfWorld + NetMatch（与对战界面同一份锁步驱动），对战 N 秒后打印最终帧的状态校验值，由 netplay_duo.sh 比对。
##   godot --headless --path game -s res://tests/netplay_duo.gd -- host <端口> <秒数>
##   godot --headless --path game -s res://tests/netplay_duo.gd -- join <IP> <端口> <秒数>

const TICK := 1000.0 / 60.0
const MAP_FILE := "map/deadtower/tower_pvp.map"
const P1 := "fighter_streetfighter"
const P2 := "mage_battlemage"

var session: NetSession
var nm: NetMatch = null
var world: DnfWorld = null
var is_host := false
var target := 1200
var _next := 0.0
var _start_at := 0.0
var _done_at := -1.0
var _rng := RandomNumberGenerator.new()
var _held := [0]
var _slots: Array = []
var _deadline := 0.0


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	is_host = a.size() > 0 and a[0] == "host"
	var port := int(a[1]) if is_host else int(a[2])
	var secs := float(a[2]) if is_host else float(a[3])
	target = int(secs * 60.0)
	session = NetSession.new()
	session.version = "duo"
	session.fingerprint = "duo"
	_rng.seed = 11 if is_host else 22
	_slots = [_load_slots(P1), _load_slots(P2)]
	var err := session.host({"name": "host"}, port) if is_host else session.join(String(a[1]), {"name": "guest"}, port)
	if err != OK:
		print("DUO ERROR connect ", err)
		quit(2)
	_deadline = Time.get_ticks_msec() + secs * 1000.0 + 40000.0


func _load_slots(cid: String) -> Array:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/quickslots/%s.json" % cid))
	return d.get("slots", []) if d is Dictionary else []


func _process(_d: float) -> bool:
	var now := float(Time.get_ticks_msec())
	if now > _deadline:
		print("DUO ERROR timeout state=%s frame=%d" % [session.STATE_NAMES[session.state], nm.frame if nm != null else -1])
		return true
	if nm == null:
		session.poll(now)
		if session.state == NetSession.State.LOBBY and is_host:
			if _start_at == 0.0:
				_start_at = now + 2000.0   # 先测 2 秒 RTT
			elif now >= _start_at:
				session.start_match(20261212, 0)
		if session.state == NetSession.State.PLAYING:
			_begin(now)
		elif session.state == NetSession.State.ENDED:
			print("DUO ERROR ended before start: ", session.end_reason)
			return true
		OS.delay_usec(500)
		return false
	if _done_at > 0.0:   # 跑完后再发 1.5 秒包，让对方补齐最后几帧
		session.poll(now)
		return now >= _done_at
	if now >= _next:
		_next += TICK
		var st := nm.tick(now, func(): return _bits(), _advance, func(): return StateHash.total(world))
		if st == "ended":
			print("DUO ERROR ended: ", session.end_reason)
			return true
		if nm.frame >= target:
			var s := session.stats()
			print("DUO FINAL side=%s frame=%d hash=%d rtt=%.1fms delay=%d wait=%.2f%% hp=%.0f/%.0f" % [
				"host" if is_host else "guest", nm.frame, StateHash.total(world), s["rtt"], s["delay"], session.wait_ratio() * 100.0,
				world.chars[0].hp, world.chars[1].hp])
			_done_at = now + 1500.0
	else:
		session.poll(now)
	OS.delay_usec(300)
	return false


func _begin(now: float) -> void:
	world = DnfWorld.new()
	world.draw_debug = false
	world._rules = DnfData.pvp_rules()
	root.add_child(world)
	world.set_physics_process(false)
	world.rng.seed = session.match_seed
	var m := DnfMap.load_map(ProjectSettings.globalize_path("res://assets_gen/pvf"), MAP_FILE)
	if m != null:
		world.set_map(m)
	var r: Rect2 = world.stage_rect
	world.add_character(P1, 0, Vector3(r.get_center().x - 120, r.get_center().y, 0), 1)
	world.add_character(P2, 1, Vector3(r.get_center().x + 120, r.get_center().y, 0), -1)
	nm = NetMatch.new(session, 0 if is_host else 1)
	_next = now


func _bits() -> int:
	if _rng.randf() < 0.08:
		_held[0] = _rng.randi() & 0xf
	var b: int = _held[0]
	if _rng.randf() < 0.25: b |= NetInputBits.ATTACK
	if _rng.randf() < 0.03: b |= NetInputBits.JUMP
	if _rng.randf() < 0.03: b |= NetInputBits.SKILL
	if nm.frame % 45 == 0:
		b |= ((nm.frame / 45) % 12 + 1) << NetInputBits.SLOT_SHIFT
	return b


func _advance(p1: int, p2: int) -> void:
	NetInputBits.apply(world.chars[0], p1, _slots[0])
	NetInputBits.apply(world.chars[1], p2, _slots[1])
	world.step(DnfConst.TICK_MS)
