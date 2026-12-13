extends "res://scripts/ui/screen_base.gd"
## 局域网联机（DESIGN.md §6.16，docs/联机设计.md）：两种模式
##   大厅：左“局域网联机”窗口（创建房间 / 手动输入 IP / 返回）+ 右“房间列表”（自动搜索，X 加入）+ 下方连接建议
##   房间：双方信息卡（职业 / 等级 / 准备 / 信号）+ 设置行（职业、等级；房主另有地图、规则）+ 准备 / 开始 / 离开
## 开局（房主“开始对战”或结算后“再来一局”）：NetSession.match_started → 填 Game.match_cfg（房主 = P1）→ netplay_battle。
## 结算界面“返回房间”带着原会话回来（setup 的 session 参数），连接不断开。

const LEFT := Rect2(24, 60, 360, 300)
const RIGHT := Rect2(404, 60, 372, 300)
const TIPS := Rect2(24, 380, 752, 150)
const ROOM := Rect2(24, 40, 752, 490)
const LEVELS := [42, 52, 60]
const ROW := 36.0            # 房间设置行距（7 行 + 卡片 + 状态栏放得下）

var mode := "lobby"          # lobby / room
var focus_col := 0            # 大厅：0 左列按钮，1 右列房间
var room_sel := 0
var ip_text := ""
var ip_edit := false
var session: NetSession = null
var discovery := NetDiscovery.new()
var status_msg := ""
var my_cls := 0
var my_lv := 2
var my_ready := false
var _fp_task := -1
var _fp_ready := false
var _handoff := false        # 进入联机对战：会话交给对战界面，不在这里关闭
var _resume: NetSession = null


## params.session：从结算界面“返回房间”带回来的会话（已连接）。
func setup(params: Dictionary) -> void:
	_resume = params.get("session")


func _ready() -> void:
	super._ready()
	_fp_task = WorkerThreadPool.add_task(NetFingerprint.compute)
	if _resume != null and _resume.state != NetSession.State.ENDED:
		session = _resume
		var info: Dictionary = session.local_info
		my_cls = maxi(0, Data.class_order.find(String(info.get("cls", Data.class_order[0]))))
		my_lv = maxi(0, LEVELS.find(int(info.get("lv", 60))))
		my_ready = false
		_connect_session(session)
		session.finish_match()
		session.send_info(_my_info())
		status_msg = "已返回房间"
		_room_items()
	else:
		discovery.start_search()
		_lobby_items()
	Sfx.music("characterselectstage")


func _exit_tree() -> void:
	discovery.stop()
	_disconnect_session()
	if _handoff:
		return
	if session != null:
		if session.state == NetSession.State.PLAYING:
			session.forfeit(Time.get_ticks_msec())
		session.close()


# ================================================================== 项目
func _lobby_items() -> void:
	mode = "lobby"
	title = "局域网联机"
	items = [
		{"key": "host", "text": "创建房间", "hint": "在本机开房间，等待同一局域网的对手加入", "act": _host},
		{"key": "ip", "text": "手动输入 IP", "hint": "搜不到房间时：输入对方房间界面显示的 IP，按 X 连接", "act": _ip_act},
		{"key": "back", "text": "返回", "hint": "返回主菜单", "act": on_back},
	]
	sel = 0
	hints = [[["↑", "↓"], "选择"], [["←", "→"], "切换列表"], [["X"], "确认"], [["C"], "返回"]]


func _room_items() -> void:
	mode = "room"
	var host := session != null and session.is_host
	items = [
		{"key": "cls", "hint": "← → 选择职业", "act": func(): pass},
		{"key": "lv", "hint": "← → 选择等级（低于 48 级没有觉醒）", "act": func(): pass},
	]
	if host:
		items.append({"key": "map", "hint": "← → 选择地图（房主）", "act": func(): pass})
		items.append({"key": "rules", "hint": "← → 单局 / 3 局 2 胜（房主）", "act": func(): pass})
	items.append({"key": "ready", "hint": "双方都准备后房主可以开始", "act": _toggle_ready})
	if host:
		items.append({"key": "start", "hint": "开始对战（双方都已准备）", "act": _start})
	items.append({"key": "leave", "hint": "离开房间", "act": _leave})
	sel = 0
	hints = [[["↑", "↓"], "选择"], [["←", "→"], "调整"], [["X"], "确认"], [["C"], "离开"]]


# ================================================================== 网络
func _fp() -> String:
	return NetFingerprint.compute() if _fp_ready else ""


func _new_session() -> NetSession:
	var s := NetSession.new()
	s.version = String(ProjectSettings.get_setting("application/config/version", ""))
	s.fingerprint = _fp()
	_connect_session(s)
	return s


var _conns: Array = []       # [信号, Callable]：离开界面时断开（会话会被对战 / 结算界面继续使用）


func _connect_session(s: NetSession) -> void:
	_conns = [[s.state_changed, _on_state], [s.room_changed, func(_r): queue_redraw()],
		[s.match_started, func(_seed, _delay): _enter_battle()]]
	for cn in _conns:
		(cn[0] as Signal).connect(cn[1])


func _disconnect_session() -> void:
	for cn in _conns:
		if (cn[0] as Signal).is_connected(cn[1]):
			(cn[0] as Signal).disconnect(cn[1])
	_conns = []


## 本方房间信息：职业、等级、准备，以及自己的快捷栏配置（对方要用它把“第 k 格”换成技能）。
func _my_info() -> Dictionary:
	var cid: String = Data.class_order[my_cls]
	return {"name": _player_name(), "cls": cid, "lv": LEVELS[my_lv], "ready": my_ready, "slots": Data.quickslots(cid)}


## 开局：房主 = P1、加入方 = P2；地图 / 规则以房主为准。
func _enter_battle() -> void:
	var me := _my_info()
	var other: Dictionary = session.remote_info
	var host_info: Dictionary = me if session.is_host else other
	var guest_info: Dictionary = other if session.is_host else me
	var c := Game.match_cfg.duplicate()
	c.merge({"mode": "netplay", "p1": String(host_info.get("cls", Data.class_order[0])), "p2": String(guest_info.get("cls", Data.class_order[0])),
		"p1_level": int(host_info.get("lv", 60)), "p2_level": int(guest_info.get("lv", 60)), "p1_weapon": "", "p2_weapon": "",
		"p1_slots": host_info.get("slots", []), "p2_slots": guest_info.get("slots", []),
		"stage": int(session.room.get("map", 0)), "rounds": int(session.room.get("rounds", 1)),
		"net_session": session, "net_side": 0 if session.is_host else 1}, true)
	Game.match_cfg = c
	_handoff = true
	discovery.stop()
	Game.goto("netplay_battle")


func _player_name() -> String:
	var n := OS.get_environment("USER")
	return n if n != "" else "玩家"


func _host() -> void:
	if not _fp_ready:
		status_msg = "正在校验数据，请稍候…"
		return
	discovery.stop()
	session = _new_session()
	session.room = {"map": 0, "rounds": Settings.rounds_to_win}
	if session.host(_my_info()) != OK:
		status_msg = "创建房间失败：端口被占用？"
		session = null
		discovery.start_search()
		return
	discovery.start_host({"name": "%s 的房间" % _player_name(), "ver": session.version,
		"enet_port": int(session.c("enet_port", 47871)), "cls": Data.class_order[my_cls]})
	status_msg = "等待对手加入…"
	_room_items()


func _join(ip: String) -> void:
	if not _fp_ready:
		status_msg = "正在校验数据，请稍候…"
		return
	session = _new_session()
	if session.join(ip, _my_info()) != OK:
		status_msg = "连接失败：%s" % ip
		session = null
		return
	status_msg = "正在连接 %s…" % ip
	_room_items()


func _ip_act() -> void:
	if ip_edit:
		ip_edit = false
		if ip_text.is_valid_ip_address():
			_join(ip_text)
		else:
			status_msg = "IP 格式不对，例如 192.168.1.23"
	else:
		ip_edit = true


func _on_state(st: int, reason: String) -> void:
	match st:
		NetSession.State.LOBBY:
			status_msg = "已连接"
			session.send_info(_my_info())
		NetSession.State.PLAYING:
			status_msg = "开局中…"
		NetSession.State.ENDED:
			status_msg = _end_text(reason)
	queue_redraw()


static func _end_text(reason: String) -> String:
	match reason:
		"version": return "双方版本不一致，无法联机"
		"closed": return "对方已离开"
		"rejected": return "对方拒绝了连接"
		"timeout": return "连接中断超过 15 秒，对局结束（无效局）"
		"outage_total", "outage_count": return "网络不稳定，对局已结束（无效局）"
		"desync": return "双方数据不同步，对局结束（无效局）"
		"quit_local": return "你已认输"
		"quit_remote": return "对方认输，你获胜"
	return "连接已结束"


func _toggle_ready() -> void:
	my_ready = not my_ready
	if session != null:
		session.send_info(_my_info())


func _start() -> void:
	if session == null or not session.is_host:
		return
	if not (my_ready and bool(session.remote_info.get("ready", false))):
		status_msg = "双方都准备后才能开始"
		Sfx.play("ui_back")
		return
	session.start_match(randi())


func _leave() -> void:
	_disconnect_session()
	if session != null:
		session.close()
		session = null
	my_ready = false
	status_msg = ""
	discovery.stop()
	discovery.start_search()
	_lobby_items()


func on_back() -> void:
	if mode == "room":
		_leave()
		return
	Game.goto("menu")


# ================================================================== 输入
func _process(d: float) -> void:
	if not _fp_ready and _fp_task >= 0 and WorkerThreadPool.is_task_completed(_fp_task):
		WorkerThreadPool.wait_for_task_completion(_fp_task)
		_fp_ready = true
	var now := float(Time.get_ticks_msec())
	discovery.poll(now)
	if session != null:
		session.poll(now)
	if ip_edit:
		time += d
		queue_redraw()
		return
	if mode == "lobby" and focus_col == 1:
		_room_list_input()
		time += d
		queue_redraw()
		return
	super._process(d)


func _room_list_input() -> void:
	var list := discovery.room_list()
	if Inputs.menu("left"):
		focus_col = 0; Sfx.play("ui_move")
	elif Inputs.menu("up") and not list.is_empty():
		room_sel = (room_sel - 1 + list.size()) % list.size(); Sfx.play("ui_move")
	elif Inputs.menu("down") and not list.is_empty():
		room_sel = (room_sel + 1) % list.size(); Sfx.play("ui_move")
	elif Inputs.menu("ok") and not list.is_empty():
		Sfx.play("ui_ok")
		_join(String(list[clampi(room_sel, 0, list.size() - 1)]["ip"]))
	elif Inputs.menu("back"):
		Sfx.play("ui_back")
		focus_col = 0


func _unhandled_key_input(e: InputEvent) -> void:
	if not ip_edit or not e is InputEventKey or not e.pressed:
		return
	var k := (e as InputEventKey).keycode
	if k >= KEY_0 and k <= KEY_9 and ip_text.length() < 15:
		ip_text += char(k)
	elif k >= KEY_KP_0 and k <= KEY_KP_9 and ip_text.length() < 15:
		ip_text += char(KEY_0 + k - KEY_KP_0)
	elif (k == KEY_PERIOD or k == KEY_KP_PERIOD) and ip_text.length() < 15:
		ip_text += "."
	elif k == KEY_BACKSPACE:
		ip_text = ip_text.substr(0, maxi(0, ip_text.length() - 1))
	elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_X:
		_ip_act()
	elif k == KEY_ESCAPE or k == KEY_C:
		ip_edit = false
	get_viewport().set_input_as_handled()


func on_lr() -> void:
	var dx := (1 if Inputs.menu("right") else 0) - (1 if Inputs.menu("left") else 0)
	if dx == 0:
		return
	if mode == "lobby":
		if dx > 0:
			focus_col = 1; Sfx.play("ui_move")
		return
	var key: String = items[sel].get("key", "")
	match key:
		"cls":
			my_cls = (my_cls + dx + Data.class_order.size()) % Data.class_order.size()
		"lv":
			my_lv = clampi(my_lv + dx, 0, LEVELS.size() - 1)
		"map":
			var r := session.room.duplicate()
			r["map"] = posmod(int(r.get("map", 0)) + dx, maxi(1, Data.maps.size()))
			session.send_room(r)
		"rules":
			var r := session.room.duplicate()
			r["rounds"] = 2 if int(r.get("rounds", 1)) == 1 else 1
			session.send_room(r)
		_:
			return
	Sfx.play("ui_move")
	if key in ["cls", "lv"]:
		my_ready = false
		if session != null:
			session.send_info(_my_info())


# ================================================================== 绘制
func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	if mode == "lobby":
		_draw_lobby()
	else:
		_draw_room()


func _draw_lobby() -> void:
	var c := UiKit.window(self, LEFT, "局域网联机")
	for i in items.size():
		var it: Dictionary = items[i]
		var r := Rect2(c.position.x + 20, c.position.y + 16 + i * 54, c.size.x - 40, 26)
		if it["key"] == "ip":
			UiKit.value_row(self, Rect2(c.position.x + 8, r.position.y - 4, c.size.x - 16, 36), "手动输入 IP",
				(ip_text + ("_" if int(time * 2) % 2 == 0 else " ")) if ip_edit else (ip_text if ip_text != "" else "未输入"),
				focus_col == 0 and sel == i, time, 170.0)
			continue
		var st := state_of(i) if focus_col == 0 else "normal"
		UiKit.button(self, r, String(it["text"]), st, "primary" if it["key"] == "host" else "secondary", time)
	UiKit.text(self, c.position + Vector2(20, 176), "本机 IP：" + ", ".join(NetDiscovery.local_ipv4()), "hint", 12)
	UiKit.text(self, c.position + Vector2(20, 196), "校验数据中…" if not _fp_ready else "数据校验完成", "hint", 12)
	var rc := UiKit.window(self, RIGHT, "房间列表")
	var list := discovery.room_list()
	if list.is_empty():
		UiKit.text(self, rc.position + Vector2(0, 100), "正在搜索同一局域网的房间…", "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x)
	for i in list.size():
		var e: Dictionary = list[i]
		var rr := Rect2(rc.position.x + 8, rc.position.y + 8 + i * 40, rc.size.x - 16, 36)
		if focus_col == 1 and i == room_sel:
			UiKit.highlight(self, rr, time)
		UiKit.text(self, rr.position + Vector2(10, 4), String(e.get("name", "房间")), "body", 12)
		var ok := String(e.get("ver", "")) == String(ProjectSettings.get_setting("application/config/version", ""))
		UiKit.text(self, rr.position + Vector2(10, 20), "%s  %s" % [e.get("ip", ""), "" if ok else "版本不同"], "hint" if ok else "warn", 12)
	_draw_tips()


func _draw_tips() -> void:
	UiKit.info_box(self, TIPS)
	var lines := [
		status_msg if status_msg != "" else ("房间列表：→ 切到右侧，↑↓ 选择，X 加入" if mode == "lobby" else ""),
		"推荐连接：两台 Mac 用雷电 / USB-C 数据线直连（雷电网桥），或都插网线接同一路由器。",
		"用 Wi-Fi 时：连 5GHz，靠近路由器，并在控制中心关闭“隔空投送”、系统设置里关闭“接力”（它们会让 Wi-Fi 间歇卡顿）。",
	]
	var y := TIPS.position.y + 14
	for i in lines.size():
		if lines[i] == "":
			continue
		y += UiKit.paragraph(self, Rect2(TIPS.position.x + 14, y, TIPS.size.x - 28, 60), lines[i], "accent" if i == 0 else "hint", 12, 16.0) + 6.0


func _draw_room() -> void:
	var host := session != null and session.is_host
	var c := UiKit.window(self, ROOM, ("我的房间" if host else "对手的房间"))
	var cards := [[_my_info(), "你"], [session.remote_info if session != null else {}, "对手"]]
	for k in 2:
		var r := Rect2(c.position.x + 8 + k * (c.size.x / 2.0), c.position.y + 8, c.size.x / 2.0 - 16, 100)
		UiKit.panel(self, r)
		var info: Dictionary = cards[k][0]
		UiKit.title_text(self, r.position + Vector2(12, 8), "%s · %s" % [cards[k][1], String(info.get("name", "等待加入…"))], 12)
		if not info.is_empty():
			UiKit.text(self, r.position + Vector2(12, 34), "%s  Lv%d" % [_cls_name(String(info.get("cls", ""))), int(info.get("lv", 60))], "body", 12)
			UiKit.text(self, r.position + Vector2(12, 56), "已准备" if bool(info.get("ready", false)) else "未准备",
				"blue" if bool(info.get("ready", false)) else "hint", 12)
		if k == 1 and session != null and session.state >= NetSession.State.LOBBY:
			var st := session.stats()
			var lvl: int = st["signal"]
			UiKit.text(self, r.position + Vector2(12, 76), "延迟 %d ms  %s" % [int(st["rtt"]), ["断开", "差", "一般", "良好"][lvl]],
				["warn", "warn", "accent", "blue"][lvl], 12)
	var y0 := c.position.y + 120
	for i in items.size():
		var it: Dictionary = items[i]
		var key: String = it["key"]
		var rr := Rect2(c.position.x + 8, y0 + i * ROW, c.size.x - 16, 34)
		match key:
			"cls": UiKit.value_row(self, rr, "职业", _cls_name(Data.class_order[my_cls]), sel == i, time, 200.0)
			"lv": UiKit.value_row(self, rr, "等级", "Lv%d" % LEVELS[my_lv], sel == i, time, 200.0)
			"map": UiKit.value_row(self, rr, "地图", String(Data.map_def(int(session.room.get("map", 0))).get("name", "")), sel == i, time, 200.0)
			"rules": UiKit.value_row(self, rr, "对局规则", "单局" if int(session.room.get("rounds", 1)) == 1 else "3 局 2 胜", sel == i, time, 200.0)
			_:
				var label: String = {"ready": "取消准备" if my_ready else "准备", "start": "开始对战", "leave": "离开房间"}[key]
				UiKit.button(self, Rect2(rr.position.x + 12, rr.position.y + 5, 200, 24), label, state_of(i), "primary" if key in ["ready", "start"] else "secondary", time)
	if not host and session != null and not session.room.is_empty():
		UiKit.text(self, Vector2(c.position.x + 300, y0 + 8), "地图：%s   规则：%s" % [String(Data.map_def(int(session.room.get("map", 0))).get("name", "")),
			"单局" if int(session.room.get("rounds", 1)) == 1 else "3 局 2 胜"], "hint", 12)
	_draw_room_status(c)


func _draw_room_status(c: Rect2) -> void:
	var r := Rect2(c.position.x, c.end.y - 56, c.size.x, 52)
	UiKit.info_box(self, r)
	var s := status_msg
	if session != null and session.is_host and session.state == NetSession.State.CONNECTING:
		s = "等待对手加入…  对方可在“搜索房间”里看到本房间，或手动输入本机 IP：" + ", ".join(NetDiscovery.local_ipv4())
	UiKit.paragraph(self, Rect2(r.position.x + 14, r.position.y + 10, r.size.x - 28, 40), s, "accent", 12, 16.0)


func _cls_name(cid: String) -> String:
	return String(Data.classes.get(cid, {}).get("name", cid))
