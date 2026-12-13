class_name NetSession
extends RefCounted
## 局域网联机会话（docs/联机设计.md）：ENet 可靠通道做握手 / 房间消息，UDP 不可靠包每帧传按键。
## 时间全部由调用方传入 now_ms（毫秒，单调递增）：游戏里传 Time.get_ticks_msec()，测试里传虚拟时钟。
##
## 用法（接入对战时）：
##   var s := NetSession.new(); s.host(info) / s.join(ip, info)
##   每帧：s.poll(now)；房间阶段 s.send_room(...)；开局 s.start_match(seed, delay)
##   对战中：s.push_local(sim_frame, bits)；var r := s.try_frame(f)；r.ok 时推进第 f 帧并 s.submit_checksum(f, StateHash.total(world))
##   等待时：s.note_wait(dt_ms)；s.clock_should_skip() 为真时本帧不推进（时钟对齐）
##   认输 / 关窗：s.forfeit(now)

signal state_changed(state: int, reason: String)
signal room_changed(room: Dictionary)
signal message(msg: Dictionary)
signal match_started(seed_value: int, delay_frames: int)   # 每次开局都发（再来一局时状态可能已是 PLAYING，state_changed 不会再触发）

enum State { IDLE, CONNECTING, LOBBY, PLAYING, RECONNECTING, RESUMING, ENDED }
const STATE_NAMES := ["IDLE", "CONNECTING", "LOBBY", "PLAYING", "RECONNECTING", "RESUMING", "ENDED"]

## 结束原因 → 是否为有效局（有效局才判胜负、计入联机战绩）
const END_VALID := {
	"quit_local": true, "quit_remote": true,
	"timeout": false, "outage_total": false, "outage_count": false, "desync": false,
	"version": false, "closed": false, "rejected": false,
}

const PROTOCOL := 1

var cfg: Dictionary = {}
var is_host := false
var state: int = State.IDLE
var end_reason := ""
var local_info: Dictionary = {}     # 本方房间信息（名字、职业、等级、准备……）
var remote_info: Dictionary = {}    # 对方
var room: Dictionary = {}           # 房主决定的：地图、规则（含 rounds）
var match_seed := 0
var lock: LockstepInput = null
var link_sim: NetLinkSim = null     # 测试注入的网络模拟层（只作用于本方发出的 UDP 包）
var fingerprint := ""               # 本方数据指纹（NetFingerprint.compute()）
var version := ""

# ENet
var _enet: ENetConnection = null
var _peer: ENetPacketPeer = null
# UDP
var _udp := PacketPeerUDP.new()
var udp_port := 0                   # 本方 UDP 端口（0 = 系统分配）
var _remote_ip := ""
var _remote_udp_port := 0

# 发送 / 测量
var _seq := 0
var _next_send_ms := 0.0
var _last_peer_ts := -1             # 对方最近一个包的 send_ts
var _last_peer_rx_ms := 0.0         # 收到它的本地时刻
var _rtt: Array = []                # 最近 rtt_window 个样本（ms）
var _in_seq_first := -1
var _in_seq_max := -1
var _in_recv := 0
var _in_window: Array = []          # 最近收到的 seq（算最近 1 秒丢包）
var out_loss := 0.0                 # 对方报告的“它收我的包”丢包率
var in_loss := 0.0

# 断线
var _last_rx_ms := -1.0
var _outage_start := 0.0
var outage_count := 0
var outage_total_ms := 0.0
var _resume_until := 0.0
var _quit_frame := -1
var _grace_until := 0.0             # 开局宽限：对方还在载入对战场景（载入是阻塞的，期间收不到包），不算断流

# 统计 / 时钟
var wait_ms := 0.0                  # 本局因缺对方按键等待的累计时长
var play_ms := 0.0                  # 本局对战时长（PLAYING 状态）
var _lead_acc := 0.0
var _lead_n := 0
var _skip_left := 0
var _frame_counter := 0

# 校验
var _local_sums := {}               # frame -> sum
var _remote_sums := {}
var _pending_sum := {}              # 下一个发出去的 {frame, sum}
var desync_frame := -1

var _now := 0.0


func _init() -> void:
	cfg = load_config()


static func load_config() -> Dictionary:
	var f := FileAccess.get_file_as_string("res://data/config/netplay.json")
	var d = JSON.parse_string(f) if f != "" else null
	return d if d is Dictionary else {}


func c(key: String, def: float) -> float:
	return float(cfg.get(key, def))


# ================================================================== 连接
## 房主：监听 ENet 端口。enet_port = 0 用配置端口。
func host(info: Dictionary, enet_port := 0) -> Error:
	is_host = true
	local_info = info.duplicate()
	_enet = ENetConnection.new()
	var port := enet_port if enet_port > 0 else int(c("enet_port", 47871))
	var err := _enet.create_host_bound("*", port, 1, 2)
	if err != OK:
		return err
	_bind_udp()
	_set_state(State.CONNECTING, "")
	return OK


func join(ip: String, info: Dictionary, enet_port := 0) -> Error:
	is_host = false
	local_info = info.duplicate()
	_enet = ENetConnection.new()
	var err := _enet.create_host(1, 2)
	if err != OK:
		return err
	_peer = _enet.connect_to_host(ip, enet_port if enet_port > 0 else int(c("enet_port", 47871)), 2)
	if _peer == null:
		return ERR_CANT_CONNECT
	_bind_udp()
	_set_state(State.CONNECTING, "")
	return OK


func _bind_udp() -> void:
	_udp.close()
	_udp.bind(udp_port, "*")
	udp_port = _udp.get_local_port()


func close() -> void:
	if _peer != null:
		_peer.peer_disconnect_now()
	if _enet != null:
		_enet.destroy()
	_enet = null
	_peer = null
	_udp.close()


func _set_state(s: int, reason: String) -> void:
	if state == s and reason == end_reason:
		return
	state = s
	if s == State.ENDED:
		end_reason = reason
	state_changed.emit(s, reason)


func end_valid() -> bool:
	return bool(END_VALID.get(end_reason, false))


## 结束后：本方是否获胜（仅有效局）；无效局返回 null。
func local_won():
	match end_reason:
		"quit_local":
			return false
		"quit_remote":
			return true
	return null


# ================================================================== ENet 消息
func _send_msg(d: Dictionary) -> void:
	if _peer == null:
		return
	_peer.send(0, JSON.stringify(d).to_utf8_buffer(), ENetPacketPeer.FLAG_RELIABLE)


func _service_enet() -> void:
	if _enet == null:
		return
	for _i in 32:
		var ev: Array = _enet.service(0)
		var t: int = ev[0]
		if t == ENetConnection.EVENT_NONE or t == ENetConnection.EVENT_ERROR:
			return
		var p: ENetPacketPeer = ev[1]
		match t:
			ENetConnection.EVENT_CONNECT:
				_peer = p
				# ENet 自身超时放宽到比我们的重连窗口还长，掉线判定交给 UDP 状态机
				var to := int(c("reconnect_timeout_ms", 15000.0))
				_peer.set_timeout(32, to + 5000, to + 10000)
				if not is_host:
					_send_msg({"t": "hello", "proto": PROTOCOL, "ver": version, "fp": fingerprint,
						"udp": udp_port, "info": local_info})
			ENetConnection.EVENT_DISCONNECT:
				if state in [State.CONNECTING, State.LOBBY]:
					_set_state(State.ENDED, "closed")
				_peer = null   # 对战中：交给 UDP 状态机（可能只是 ENet 先超时）
			ENetConnection.EVENT_RECEIVE:
				var d = JSON.parse_string(p.get_packet().get_string_from_utf8())
				if d is Dictionary:
					_on_msg(d, p)


func _on_msg(d: Dictionary, p: ENetPacketPeer) -> void:
	match String(d.get("t", "")):
		"hello":   # 房主收到
			if int(d.get("proto", 0)) != PROTOCOL or String(d.get("ver", "")) != version or String(d.get("fp", "")) != fingerprint:
				_peer = p
				_send_msg({"t": "reject", "reason": "version"})
				_enet.flush()
				_set_state(State.ENDED, "version")
				return
			_peer = p
			_remote_ip = p.get_remote_address()
			_remote_udp_port = int(d.get("udp", 0))
			remote_info = d.get("info", {})
			_send_msg({"t": "welcome", "udp": udp_port, "info": local_info, "room": room})
			_set_state(State.LOBBY, "")
			room_changed.emit(room)
		"welcome":
			_remote_ip = p.get_remote_address()
			_remote_udp_port = int(d.get("udp", 0))
			remote_info = d.get("info", {})
			room = d.get("room", {})
			_set_state(State.LOBBY, "")
			room_changed.emit(room)
		"reject":
			_set_state(State.ENDED, "version" if String(d.get("reason", "")) == "version" else "rejected")
		"info":    # 对方职业 / 等级 / 准备状态变化
			remote_info = d.get("info", {})
			room_changed.emit(room)
		"room":    # 房主改地图 / 规则
			room = d.get("room", {})
			room_changed.emit(room)
		"start":
			_begin(int(d.get("seed", 0)), int(d.get("delay", 2)))
		"quit":
			_on_remote_quit(int(d.get("frame", -1)))
		_:
			message.emit(d)


## 房间阶段：更新本方信息（职业、等级、准备）。
func send_info(info: Dictionary) -> void:
	local_info = info.duplicate()
	_send_msg({"t": "info", "info": local_info})


## 自定义可靠消息（结算界面的“再来一局 / 返回房间”等）；对方收到后经 message 信号转出。
func send_custom(d: Dictionary) -> void:
	_send_msg(d)


## 本方回到房间（结算后“返回房间”）：停止发按键包、改发 PING，连接保留。对局中途不要调用（应走 forfeit）。
func finish_match() -> void:
	if state in [State.PLAYING, State.RECONNECTING, State.RESUMING]:
		_set_state(State.LOBBY, "")


## 房主：更新地图 / 规则。
func send_room(r: Dictionary) -> void:
	room = r.duplicate()
	_send_msg({"t": "room", "room": room})
	room_changed.emit(room)


## 房主：双方都准备后开局。seed 用于 world.rng；delay 为 0 时按测得的 RTT 计算。
func start_match(seed_value: int, delay_frames := 0) -> void:
	var d := delay_frames if delay_frames > 0 else recommend_delay()
	_send_msg({"t": "start", "seed": seed_value, "delay": d})
	_begin(seed_value, d)


func _begin(seed_value: int, delay_frames: int) -> void:
	match_seed = seed_value
	lock = LockstepInput.new(delay_frames, int(c("redundancy_frames", 8)), int(c("redundancy_max", 16)))
	wait_ms = 0.0
	play_ms = 0.0
	outage_count = 0
	outage_total_ms = 0.0
	_local_sums.clear()
	_remote_sums.clear()
	_pending_sum = {}
	desync_frame = -1
	_last_rx_ms = _now
	_grace_until = _now + c("start_grace_ms", 20000.0)
	_lead_acc = 0.0
	_lead_n = 0
	_skip_left = 0
	_set_state(State.PLAYING, "")
	match_started.emit(seed_value, delay_frames)


# ================================================================== 每帧
func poll(now_ms: float) -> void:
	var dt := maxf(0.0, now_ms - _now) if _now > 0.0 else 0.0
	_now = now_ms
	_service_enet()
	_recv_udp()
	if link_sim != null and _remote_udp_port > 0:
		for b in link_sim.due(now_ms):
			_udp.set_dest_address(_remote_ip, _remote_udp_port)
			_udp.put_packet(b)
	if state == State.PLAYING:
		play_ms += dt
	_update_link(now_ms)
	if _remote_udp_port > 0 and state in [State.LOBBY, State.PLAYING, State.RECONNECTING, State.RESUMING] and now_ms >= _next_send_ms:
		_next_send_ms = now_ms + c("tick_ms", 16.6667)
		_send_udp(now_ms)


func _send_udp(now_ms: float) -> void:
	var p := {
		"seq": _seq, "send_ts": int(now_ms),
		"echo_ts": _last_peer_ts if _last_peer_ts >= 0 else 0,
		"echo_hold": int(now_ms - _last_peer_rx_ms) if _last_peer_ts >= 0 else 0,
		"in_loss": int(in_loss * 1000.0),
	}
	_seq += 1
	if lock != null and state != State.LOBBY:
		var o := lock.outgoing()
		p["type"] = NetCodec.Type.INPUT
		p["ack"] = lock.remote_head
		p["first"] = o["first"]
		p["inputs"] = o["inputs"]
		if not _pending_sum.is_empty():
			p["sum_frame"] = _pending_sum["frame"]
			p["sum"] = _pending_sum["sum"]
			_pending_sum = {}
	else:
		p["type"] = NetCodec.Type.PING
	_raw_send(now_ms, NetCodec.encode(p))


func _raw_send(now_ms: float, b: PackedByteArray) -> void:
	if link_sim != null:
		link_sim.send(now_ms, b)
		return
	_udp.set_dest_address(_remote_ip, _remote_udp_port)
	_udp.put_packet(b)


func _recv_udp() -> void:
	while _udp.get_available_packet_count() > 0:
		var b := _udp.get_packet()
		if _remote_ip != "" and _udp.get_packet_ip() != _remote_ip and _remote_ip != "127.0.0.1":
			continue
		var p := NetCodec.decode(b)
		if p.is_empty():
			continue
		_on_udp(p)


func _on_udp(p: Dictionary) -> void:
	_last_rx_ms = _now
	# 往返延迟：now − 对方回显的我方时间戳 − 对方持有时长（时间戳是 u32 毫秒，按回绕处理）
	if int(p["echo_ts"]) > 0:
		var rtt := float((int(_now) - int(p["echo_ts"])) & 0xffffffff) - float(p["echo_hold"])
		if rtt >= 0.0 and rtt < 5000.0:
			_rtt.append(rtt)
			while _rtt.size() > int(c("rtt_window", 120.0)):
				_rtt.pop_front()
	_last_peer_ts = int(p["send_ts"])
	_last_peer_rx_ms = _now
	_count_in(int(p["seq"]))
	out_loss = float(p["in_loss"]) / 1000.0
	match int(p["type"]):
		NetCodec.Type.INPUT:
			if lock != null:
				lock.receive(int(p["first"]), p["inputs"], int(p["ack"]))
			if p.has("sum"):
				_remote_sums[int(p["sum_frame"])] = int(p["sum"])
				_check_sum(int(p["sum_frame"]))
		NetCodec.Type.QUIT:
			_on_remote_quit(int(p["frame"]))


func _count_in(seq: int) -> void:
	if _in_seq_first < 0:
		_in_seq_first = seq
	_in_seq_max = maxi(_in_seq_max, seq)
	_in_recv += 1
	_in_window.append(seq)
	while _in_window.size() > 60:
		_in_window.pop_front()
	if _in_window.size() >= 10:
		var lo: int = _in_window.min()
		var hi: int = _in_window.max()
		in_loss = clampf(1.0 - float(_in_window.size()) / float(hi - lo + 1), 0.0, 1.0)


# ================================================================== 断线状态机（§5）
func _update_link(now_ms: float) -> void:
	if not state in [State.PLAYING, State.RECONNECTING, State.RESUMING]:
		return
	if state == State.PLAYING and not remote_started() and now_ms < _grace_until:
		_last_rx_ms = now_ms   # 对方载入中：宽限期内不判断流（超过宽限仍没开始 → 正常走断流 / 超时）
		return
	var silent := now_ms - _last_rx_ms
	match state:
		State.PLAYING, State.RESUMING:
			if silent > c("stall_ms", 1000.0):
				outage_count += 1
				_outage_start = _last_rx_ms
				if outage_count >= int(c("outage_max_count", 5.0)):
					_set_state(State.ENDED, "outage_count")
					return
				_set_state(State.RECONNECTING, "")
			elif state == State.RESUMING and now_ms >= _resume_until:
				_set_state(State.PLAYING, "")
		State.RECONNECTING:
			var cur := now_ms - _outage_start
			if silent <= c("stall_ms", 1000.0):   # 包又到了：补齐靠冗余 + 对方按 ack 补发；倒计时后继续
				outage_total_ms += _last_rx_ms - _outage_start
				_resume_until = now_ms + c("resume_countdown_ms", 3000.0)
				_set_state(State.RESUMING, "")
			elif cur > c("reconnect_timeout_ms", 15000.0):
				_set_state(State.ENDED, "timeout")
			elif outage_total_ms + cur > c("outage_total_ms", 60000.0):
				_set_state(State.ENDED, "outage_total")


## 重连倒计时剩余毫秒（RESUMING 时显示“3、2、1”）。
func resume_left_ms() -> float:
	return maxf(0.0, _resume_until - _now) if state == State.RESUMING else 0.0


## 断流已持续毫秒（RECONNECTING 时显示“正在重连… N 秒”）。
func outage_ms() -> float:
	return _now - _outage_start if state == State.RECONNECTING else 0.0


# ================================================================== 认输
## 本方认输（暂停菜单“认输” / 关闭窗口前调用）：UDP 连发 quit_resend 次 + ENet 可靠消息。
func forfeit(now_ms: float, frame := -1) -> void:
	if state == State.ENDED:
		return
	var b := NetCodec.encode({"type": NetCodec.Type.QUIT, "seq": _seq, "send_ts": int(now_ms), "frame": frame})
	_seq += 1
	if _remote_udp_port > 0:
		for _i in int(c("quit_resend", 5.0)):
			_raw_send(now_ms, b)
	_send_msg({"t": "quit", "frame": frame})
	if _enet != null:
		_enet.flush()
	_set_state(State.ENDED, "quit_local")


func _on_remote_quit(frame: int) -> void:
	if state == State.ENDED:
		return
	_quit_frame = frame
	_set_state(State.ENDED, "quit_remote")


# ================================================================== 锁步接口
func push_local(sim_frame: int, bits: int) -> void:
	if lock != null:
		lock.add_local(sim_frame, bits)


## 第 f 帧双方按键；不在 PLAYING（断线 / 倒计时 / 结束）或缺对方按键时 ok = false。
func try_frame(f: int) -> Dictionary:
	if state != State.PLAYING or lock == null:
		return {"ok": false, "reason": STATE_NAMES[state]}
	var r := lock.inputs_for(f)
	if not r["ok"]:
		r["reason"] = "wait"
	else:
		lock.forget_before(f)
	return r


## 对方的对战场景已经开始发按键（收到过对方任何一帧）。
func remote_started() -> bool:
	return lock != null and lock._remote_max >= 0


func note_wait(dt_ms: float) -> void:
	wait_ms += dt_ms


func wait_ratio() -> float:
	return wait_ms / maxf(1.0, play_ms)


## 时钟对齐（§4.2）：本地平均领先对方 ≥ clock_sync_lead_frames 时，每 clock_sync_window 帧少推进 1 帧。
## 调用方在准备推进一帧前调用；返回 true 表示这一帧先不推进（只采样按键、发包）。
func clock_should_skip() -> bool:
	if lock == null or state != State.PLAYING:
		return false
	var one_way := rtt_ms() / 2.0 / c("tick_ms", 16.6667)
	_lead_acc += lock.lead_frames(one_way)
	_lead_n += 1
	_frame_counter += 1
	var win := int(c("clock_sync_window", 30.0))
	if _lead_n >= win:
		var avg := _lead_acc / float(_lead_n)
		_lead_acc = 0.0
		_lead_n = 0
		if avg >= c("clock_sync_lead_frames", 1.0):
			_skip_left = 1
	if _skip_left > 0:
		_skip_left -= 1
		return true
	return false


# ================================================================== 校验（不同步检测）
## 推进完第 f 帧后调用；每 checksum_every_frames 帧发一次给对方比对。
func submit_checksum(f: int, sum: int) -> void:
	if f % int(c("checksum_every_frames", 60.0)) != 0:
		return
	_local_sums[f] = sum
	_pending_sum = {"frame": f, "sum": sum}
	_check_sum(f)
	for k in _local_sums.keys():
		if k < f - 600:
			_local_sums.erase(k)
			_remote_sums.erase(k)


func _check_sum(f: int) -> void:
	if _local_sums.has(f) and _remote_sums.has(f) and _local_sums[f] != _remote_sums[f]:
		desync_frame = f
		_set_state(State.ENDED, "desync")


# ================================================================== 测量 / 延迟
func _pct(arr: Array, q: float) -> float:
	if arr.is_empty():
		return 0.0
	var s := arr.duplicate()
	s.sort()
	return float(s[clampi(int(ceil(q * s.size())) - 1, 0, s.size() - 1)])


func rtt_ms() -> float:
	return _pct(_rtt, 0.5)


func rtt_p95() -> float:
	return _pct(_rtt, 0.95)


func jitter_ms() -> float:
	return maxf(0.0, rtt_p95() - rtt_ms())


## 开局延迟帧数：ceil((RTT p95 / 2 + 抖动余量) / 帧长)，丢包 > 5% 再 +1、> 20% 再 +1（丢一个包要等下一包补上，估），
## 夹在 [delay_min, delay_max]。
func recommend_delay() -> int:
	var tick := c("tick_ms", 16.6667)
	var ms := rtt_p95() / 2.0 + jitter_ms()
	var d := int(ceil(ms / tick))
	var loss := maxf(in_loss, out_loss)
	if loss > 0.05:
		d += 1
	if loss > 0.20:
		d += 1
	return clampi(d, int(c("delay_min_frames", 2.0)), int(c("delay_max_frames", 6.0)))


## 局间调整（§4.1）：上一局等待超过 5% → +1；几乎不等 → −1；夹在范围内。
func next_round_delay() -> int:
	var cur := lock.delay if lock != null else recommend_delay()
	var r := wait_ratio()
	if r > c("round_wait_ratio_up", 0.05):
		cur += 1
	elif r < c("round_wait_ratio_down", 0.005):
		cur -= 1
	return clampi(cur, int(c("delay_min_frames", 2.0)), int(c("delay_max_frames", 6.0)))


## 信号格 0~3：3 = 绿（< rtt_green 且丢包低）、2 = 黄、1 = 红、0 = 断线。
func signal_level() -> int:
	if state in [State.RECONNECTING, State.ENDED]:
		return 0
	var r := rtt_ms()
	if maxf(in_loss, out_loss) > c("loss_red_ratio", 0.1) or r > c("rtt_yellow_ms", 80.0):
		return 1
	return 3 if r < c("rtt_green_ms", 30.0) else 2


## 哪一方不稳定（估）：本方发出的包丢得明显更多 → 本机上行差；对方发来的包丢得更多 → 对方。
func unstable_side() -> String:
	if in_loss < 0.02 and out_loss < 0.02:
		return ""
	if out_loss > in_loss * 1.5:
		return "local"
	if in_loss > out_loss * 1.5:
		return "remote"
	return "both"


func stats() -> Dictionary:
	return {
		"state": STATE_NAMES[state], "rtt": rtt_ms(), "rtt_p95": rtt_p95(), "jitter": jitter_ms(),
		"in_loss": in_loss, "out_loss": out_loss, "delay": lock.delay if lock != null else 0,
		"wait_ratio": wait_ratio(), "signal": signal_level(), "unstable": unstable_side(),
		"outages": outage_count, "outage_total_ms": outage_total_ms,
	}
