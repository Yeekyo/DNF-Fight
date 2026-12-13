class_name NetMatch
extends RefCounted
## 延迟锁步驱动（docs/联机设计.md §2~§5）：联机对战界面（netplay_battle.gd）和 netplay_battle_check 共用。
## 每个游戏帧调用一次 tick()：
##   poll 网络 → 采样本地按键（每个模拟帧只采一次）→ 时钟对齐 → 双方第 f 帧按键齐了就推进一帧，否则记等待。
## 推进由调用方的 advance(p1_bits, p2_bits) 完成（battle._sim_tick 或测试里的 world.step）；
## 每 checksum_every_frames 帧用 hash_fn() 算状态校验值交给对方比对。

const TICK := 1000.0 / 60.0

var session: NetSession
var local_side := 0          # 0 = 房主 = P1；1 = 加入方 = P2
var frame := 0               # 下一个要推进的模拟帧
var waiting_ms := 0.0        # 连续等待对方按键的时长（> 200ms 显示“等待对方…”）
var input_log: Array = []    # 每帧双方按键 [p1, p2]（不同步排查用）
var _sampled := -1
var _sum_every := 60


func _init(s: NetSession, side: int) -> void:
	session = s
	local_side = side
	_sum_every = int(s.c("checksum_every_frames", 60.0)) if s != null else 60


## 返回：ok（推进了一帧）/ wait（缺对方按键）/ skip（时钟对齐让一帧）/ paused（断线重连或 3·2·1）/ ended。
func tick(now_ms: float, sample: Callable, advance: Callable, hash_fn: Callable) -> String:
	session.poll(now_ms)
	if session.state == NetSession.State.ENDED:
		return "ended"
	if session.state != NetSession.State.PLAYING:
		waiting_ms = 0.0
		return "paused"
	if _sampled < frame:
		_sampled = frame
		session.push_local(frame, int(sample.call()))
	if session.clock_should_skip():
		return "skip"
	var r := session.try_frame(frame)
	if not r.get("ok", false):
		if String(r.get("reason", "")) == "wait":
			if session.remote_started():   # 开局等对方载入不计入等待比例（局间延迟调整只看对战中的网络）
				session.note_wait(TICK)
			waiting_ms += TICK
			return "wait"
		waiting_ms = 0.0
		return "paused"
	waiting_ms = 0.0
	var p1: int = r["local"] if local_side == 0 else r["remote"]
	var p2: int = r["remote"] if local_side == 0 else r["local"]
	input_log.append([p1, p2])
	advance.call(p1, p2)
	if frame % _sum_every == 0:
		session.submit_checksum(frame, int(hash_fn.call()))
	frame += 1
	return "ok"


## 不同步时写排查快照：user://netplay/desync_<时间>_<房主|加入方>.json（本局全部按键 + 当前状态分组校验值）。
func dump_desync(world, extra := {}) -> String:
	DirAccess.make_dir_recursive_absolute("user://netplay")
	var path := "user://netplay/desync_%d_%s.json" % [int(Time.get_unix_time_from_system()), "host" if local_side == 0 else "guest"]
	var d := {
		"desync_frame": session.desync_frame, "frame": frame, "local_side": local_side, "seed": session.match_seed,
		"delay": session.lock.delay if session.lock != null else 0, "inputs": input_log,
		"components": StateHash.components(world) if world != null else {},
	}
	d.merge(extra)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d))
	return path
