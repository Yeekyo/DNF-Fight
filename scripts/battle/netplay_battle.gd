extends "res://scripts/battle/battle.gd"
## 局域网联机对战（docs/联机设计.md，DESIGN.md §6.16）：在 battle.gd 的回合流程上换成延迟锁步。
##   - 每个物理帧只采样本地按键并交给 NetMatch；双方第 f 帧按键都到齐才调用 _sim_tick 推进一帧，缺数据时逻辑停住、画面照常。
##   - 房主 = P1、加入方 = P2；镜头和底部 HUD 跟本机玩家（view_idx）。
##   - 每个新回合的 world.rng 用开局种子 + 回合序号设种子；KO 慢动作改为固定节拍（每 3 帧推进 1 帧），双方逐位一致。
##   - 暂停菜单只有“继续 / 出招表 / 认输”，打开时世界照常推进（本机发空按键）。
##   - 关窗：先发认输包再退出。断线超时 / 反复断线 / 不同步 = 无效局。

const KO_SLOW_EVERY := 3            # KO 慢动作：每 3 帧推进 1 帧（≈ 原来的 ×0.3，估）
const NetOverlay := preload("res://scripts/battle/netplay_overlay.gd")

var session: NetSession = null
var net: NetMatch = null
var sampler: Sampler = null
var _bits := [0, 0]                 # 当前推进帧双方按键（_feed_inputs 用）
var _round_seq := 0
var _ko_frames := 0
var _ended := false
var overlay = null


func _ready() -> void:
	session = Game.match_cfg.get("net_session")
	var side := int(Game.match_cfg.get("net_side", 0))
	view_idx = side
	net = NetMatch.new(session, side)
	sampler = Sampler.new(["kb_solo", "pad0"], 12)
	get_tree().auto_accept_quit = false
	super._ready()
	rounds_to_win = maxi(1, int(Game.match_cfg.get("rounds", 1)))   # 房主定的规则（不用本机设置）
	player_sources = [[], []]
	player_sources[side] = ["kb_solo", "pad0"]   # HUD：本机玩家的快捷栏键名角标；暂停键
	for i in 2:
		var s = Game.match_cfg.get("p%d_slots" % (i + 1))
		if s is Array and not s.is_empty():
			slots[i] = Data._pad_slots(s)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	overlay = NetOverlay.new()
	overlay.battle = self
	layer.add_child(overlay)


func _exit_tree() -> void:
	super._exit_tree()
	get_tree().auto_accept_quit = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if session != null and not _ended:
			session.forfeit(Time.get_ticks_msec(), net.frame if net != null else -1)
			session.close()
		get_tree().quit()


func _world_created() -> void:
	if session != null:
		world.rng.seed = session.match_seed + _round_seq * 7919
	_round_seq += 1


func _make_ai() -> void:
	ais = [null, null]


func _dummy(_dt: float) -> void:
	pass


func player_label(i: int) -> String:
	return "你" if i == view_idx else "对手"


func pause_items() -> Array:
	return ["继续", "出招表", "认输"]


func _pause_action(item: String) -> void:
	if item == "认输":
		paused = false
		if session != null:
			session.forfeit(Time.get_ticks_msec(), net.frame)


# ================================================================== 锁步
func _physics_process(_d: float) -> void:
	if world == null or _ended:
		return
	_handle_pause()
	var st := net.tick(float(Time.get_ticks_msec()), func(): return sampler.sample(paused),
		_advance, func(): return StateHash.total(world))
	if st == "ended":
		_net_end()
		return
	if st != "ok":   # 等待 / 重连：逻辑停住，镜头和血条延迟段照常（画面不跳）
		_update_camera(false)


func _advance(p1: int, p2: int) -> void:
	_bits = [p1, p2]
	_sim_tick(DnfConst.TICK_MS)


func _feed_inputs(lock: bool) -> void:
	for i in 2:
		NetInputBits.apply(players[i], 0 if lock else int(_bits[i]), slots[i])


func _ko_step(dt: float, slow: bool) -> void:
	if not slow:
		_ko_frames = 0
		world.step(dt)
		return
	_ko_frames += 1
	if _ko_frames % KO_SLOW_EVERY == 0:
		world.step(dt)


func _round_over() -> void:
	if winner >= 0:
		wins[winner] += 1
	var done: bool = rounds_to_win <= 1 or (winner >= 0 and wins[winner] >= rounds_to_win)
	if not done:
		if winner >= 0:
			round_no += 1
		start_round()
		return
	# 正常分出胜负：会话保持 PLAYING（结算界面继续发包，对方补齐最后几帧；“再来一局”由结算界面发起）
	_finish({"valid": true, "reason": "ko"}, winner)


## 会话结束（认输 / 对方认输 / 超时 / 反复断线 / 不同步）。
func _net_end() -> void:
	var reason := session.end_reason
	var w := -1
	var won = session.local_won()
	if won != null:
		w = view_idx if won else 1 - view_idx
	var extra := {}
	if reason == "desync":
		extra["desync_dump"] = net.dump_desync(world, {"p1": cfg["p1"], "p2": cfg["p2"]})
	extra["valid"] = session.end_valid()
	extra["reason"] = reason
	_finish(extra, w)


func _finish(net_info: Dictionary, w: int) -> void:
	if _ended:
		return
	_ended = true
	if w >= 0 and net_info.get("reason", "") != "ko":
		wins[w] = maxi(wins[w], 1)
	net_info["side"] = view_idx
	net_info["frames"] = net.frame
	net_info["stats"] = session.stats() if session != null else {}
	Game.last_result = {"winner": w, "mode": "netplay", "p1": cfg["p1"], "p2": cfg["p2"],
		"wins": wins.duplicate(), "time": total_ms / 1000.0, "damage": dealt.duplicate(), "net": net_info}
	Records.on_netplay_end(Game.last_result)
	Game.goto("result")


## 本地设备采样器（NetInputBits 不能引用自动加载的 Inputs：headless 测试脚本里没有自动加载）：按住状态 + 快捷栏“新按下”边沿（跨帧记忆上一帧的格子状态）。
class Sampler:
	var sources: Array = []
	var slot_count := 12
	var _prev := {}

	func _init(srcs: Array, n := 12) -> void:
		sources = srcs
		slot_count = n

	## locked：暂停菜单打开等情况，发送空按键（但仍要每帧采样一次，保持边沿状态）。
	func sample(locked: bool) -> int:
		var st: Dictionary = Inputs.read(sources) if not locked else {"x": 0, "y": 0, "held": {}}
		var held: Dictionary = st["held"]
		var slot := 0
		for k in slot_count:
			var name := "s%d" % (k + 1)
			var now := held.has(name)
			if now and not _prev.get(name, false) and slot == 0:
				slot = k + 1
			_prev[name] = now
		return NetInputBits.encode(st, slot)
