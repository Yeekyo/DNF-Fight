extends "res://scripts/ui/screen_base.gd"
## 结算（DESIGN.md §6.8）：对战前背景 + 胜者转职立绘，上方原版黑色横幅（pvp_result 46）+ 原版胜负图
## （interface2/pvp/pvp_result：10 胜利！、9 失败，带“在决斗中获胜！/落败。”字样），
## 下方“对局结果”窗口（胜者 / 比分 / 用时 / 总伤害）+ 三个横排按钮（← → 切换）。
## 人机对战按玩家（P1）视角显示胜利 / 失败；双人对战显示胜者。
## 闯关（DESIGN.md §6.12）：窗口右半是段位结算——原版段位小字、决斗经验条从旧值涨到新值（1 秒）、获得经验；
## 升段 / 得称号时在横幅下弹出原版段位大字（2 倍，称号叠发光版闪烁），解锁开局等级时提示；按钮换成“继续闯关 / 返回主菜单”。
## 死亡之塔（DESIGN.md §6.15）：倒下用失败图（9），最高开放层通关用胜利图（10），中途离开写“离开死亡之塔”；
## 窗口“死亡之塔结算”：起始层 → 到达层、用时、击败数、本次通关层数、最高纪录 / 新纪录；按钮“再次挑战 / 返回死亡之塔 / 返回主菜单”。

const RESULT := "interface2/pvp/pvp_result/pvp_result"
const WIN := Rect2(120, 360, 560, 160)
const LADDER_WIN := Rect2(120, 340, 560, 190)   # 闯关结算多一块段位信息
const TOWER_WIN := Rect2(120, 340, 560, 190)
const BANNER_Y := 40.0

var rows: Array = []      # [[标签, 值], ...]
var lad: Dictionary = {}  # 闯关报告（Records.on_match_end）
var tower: Dictionary = {}  # 死亡之塔报告（TowerRun.finish + records）
var net: Dictionary = {}    # 局域网联机：{valid, reason, side, stats}（netplay_battle._finish）
var session: NetSession = null
var _rematch_local := false
var _rematch_remote := false
var _remote_left := false
var _net_msg := ""
var _conns: Array = []


func _ready() -> void:
	super._ready()
	var r: Dictionary = Game.last_result
	var w: int = r.get("winner", 0)
	var wins: Array = r.get("wins", [0, 0])
	var who := "平局"
	if w >= 0:
		var cid: String = r.get("p1", "") if w == 0 else r.get("p2", "")
		var lvl := int(Game.match_cfg.get("p%d_level" % (w + 1), 60))
		who = "%s  %s  Lv%d" % ["P1" if w == 0 else ("P2" if r.get("mode") == "pvp" else "CPU"), Data.classes.get(cid, {}).get("name", ""), lvl]
	rows = [["胜者", who], ["比分", "%d : %d" % [wins[0], wins[1]]], ["用时", "%d 秒" % int(r.get("time", 0))]]
	if r.get("damage") is Array:
		rows.append(["总伤害", "%d : %d" % [int(r["damage"][0]), int(r["damage"][1])]])
	items = [
		{"text": "再来一局", "act": func(): Game.goto("battle")},
		{"text": "重新选择", "act": func(): Game.goto("select")},
		{"text": "返回主菜单", "act": func(): Game.goto("menu")},
	]
	lad = r.get("ladder", {}) if r.get("ladder") is Dictionary else {}
	if not lad.is_empty():
		items = [
			{"text": "继续闯关", "act": func(): Game.goto("ladder")},
			{"text": "返回主菜单", "act": func(): Game.goto("menu")},
		]
		if r.get("forfeit", false):
			rows[0] = ["胜者", "认输"]
	tower = r.get("tower", {}) if r.get("tower") is Dictionary else {}
	if not tower.is_empty():
		var rec: Dictionary = tower.get("records", {})
		var k: Dictionary = tower.get("kills", {})
		var reached := int(tower.get("reached", 0))
		rows = [["挑战", "第 %d 层 → %s" % [int(tower.get("start", 1)), ("通关第 %d 层" % reached) if reached > 0 else "未通关一层"]],
			["用时", "%d 秒" % int(float(tower.get("ms", 0)) / 1000.0)],
			["击败", "APC %d   怪物 %d" % [int(k.get("apc", 0)), int(k.get("monster", 0))]],
			["通关", "%d 层" % tower.get("cleared", []).size()],
			["最高", ("第 %d 层（新纪录！）" if rec.get("new_best", false) else "第 %d 层") % int(rec.get("best_floor", reached))]]
		items = [
			{"text": "再次挑战", "act": func(): Game.goto("tower_battle")},
			{"text": "返回死亡之塔", "act": func(): Game.goto("tower")},
			{"text": "返回主菜单", "act": func(): Game.goto("menu")},
		]
	net = r.get("net", {}) if r.get("net") is Dictionary else {}
	if r.get("mode") == "netplay":
		_setup_net(r)
	hints = [[["←", "→"], "选择"], [["X"], "确认"], [["C"], "主菜单"]]
	Sfx.music("result", false)   # 原版 M_RESULT 只播一遍


# ================================================================== 局域网联机（DESIGN.md §6.16）
## 行：胜负（你 / 对手）、结束方式、比分、用时、伤害、网络（平均延迟 / 输入延迟帧）。
## 按钮：再来一局（双方都按才开局，房主按上一局等待比例调整输入延迟）/ 返回房间（连接保留）/ 离开（断开、回主菜单）。
## 无效局（超时 / 反复断线 / 不同步）不判胜负，“再来一局”不可用。
func _setup_net(r: Dictionary) -> void:
	session = Game.match_cfg.get("net_session")
	var side := int(net.get("side", 0))
	var w := int(r.get("winner", -1))
	var me := String(r.get("p%d" % (side + 1), ""))
	var other := String(r.get("p%d" % (2 - side), ""))
	var who := "无效局" if not net.get("valid", false) else ("平局" if w < 0 else ("你  " + _cname(me) if w == side else "对手  " + _cname(other)))
	var st: Dictionary = net.get("stats", {})
	var wins: Array = r.get("wins", [0, 0])
	rows = [["胜者", who], ["结束", _reason_text(String(net.get("reason", "")))],
		["比分", "%d : %d" % [int(wins[side]), int(wins[1 - side])]], ["用时", "%d 秒" % int(r.get("time", 0))]]
	if r.get("damage") is Array:
		rows.append(["伤害", "%d : %d" % [int(r["damage"][side]), int(r["damage"][1 - side])]])
	rows.append(["网络", "延迟 %d ms · 输入延迟 %d 帧" % [int(st.get("rtt", 0)), int(st.get("delay", 0))]])
	if net.has("desync_dump"):
		_net_msg = "已保存排查文件：" + String(net["desync_dump"]).get_file()
	items = [
		{"text": "再来一局", "act": _rematch},
		{"text": "返回房间", "act": _back_room},
		{"text": "离开", "act": _leave_net},
	]
	if session != null:
		_conns = [[session.message, _on_net_msg], [session.state_changed, _on_net_state],
			[session.match_started, func(_s, _d): _start_rematch()]]
		for cn in _conns:
			(cn[0] as Signal).connect(cn[1])


func _exit_tree() -> void:
	for cn in _conns:
		if (cn[0] as Signal).is_connected(cn[1]):
			(cn[0] as Signal).disconnect(cn[1])
	_conns = []


static func _cname(cid: String) -> String:
	return String(Data.classes.get(cid, {}).get("name", cid))


static func _reason_text(reason: String) -> String:
	match reason:
		"ko": return "分出胜负"
		"quit_local": return "你认输了"
		"quit_remote": return "对方认输"
		"timeout": return "连接中断超过 15 秒（无效局）"
		"outage_total", "outage_count": return "网络不稳定（无效局）"
		"desync": return "双方数据不同步（无效局）"
	return reason


func _net_alive() -> bool:
	return session != null and session.state in [NetSession.State.PLAYING, NetSession.State.LOBBY, NetSession.State.RESUMING]


func _can_rematch() -> bool:
	return _net_alive() and net.get("reason", "") == "ko" and not _remote_left


func _process(d: float) -> void:
	if session != null:
		session.poll(float(Time.get_ticks_msec()))
	super._process(d)


func _rematch() -> void:
	if not _can_rematch():
		Sfx.play("ui_back")
		_net_msg = "对方已离开，无法再来一局" if _remote_left or not _net_alive() else "这一局不能直接再来，请返回房间"
		return
	if _rematch_local:
		return
	_rematch_local = true
	session.send_custom({"t": "rematch"})
	_net_msg = "等待对方确认再来一局…"
	_try_rematch()


func _try_rematch() -> void:
	if _rematch_local and _rematch_remote and session.is_host:
		session.start_match(randi(), session.next_round_delay())   # 局间按上一局等待比例 ±1 帧


func _start_rematch() -> void:
	Game.goto("netplay_battle")


func _on_net_msg(d: Dictionary) -> void:
	match String(d.get("t", "")):
		"rematch":
			_rematch_remote = true
			_net_msg = "对方想再来一局" if not _rematch_local else _net_msg
			_try_rematch()
		"back_room":
			_remote_left = true
			_net_msg = "对方已返回房间"


func _on_net_state(st: int, _reason: String) -> void:
	if st == NetSession.State.ENDED:
		_remote_left = true
		_net_msg = "连接已断开"


func _back_room() -> void:
	if not _net_alive():
		_leave_net()
		return
	session.send_custom({"t": "back_room"})
	var s := session
	_exit_tree()
	Game.goto("netplay", {"session": s})


func _leave_net() -> void:
	if session != null:
		session.send_custom({"t": "back_room"})
		session.close()
	Game.goto("menu")


## 按钮横排：← → 切换焦点（↑↓ 由基类处理，同样循环）。
func on_lr() -> void:
	var d := 0
	if Inputs.menu("left"): d = -1
	if Inputs.menu("right"): d = 1
	if d != 0:
		sel = (sel + d + items.size()) % items.size()
		Sfx.play("ui_move")


func on_back() -> void:
	if not net.is_empty() or Game.last_result.get("mode") == "netplay":
		_leave_net()
		return
	Game.goto("menu")


func draw_screen() -> void:
	UiKit.prep_bg(self)
	var r: Dictionary = Game.last_result
	var w: int = r.get("winner", 0)
	if not tower.is_empty():
		_draw_tower(r)
		return
	if r.get("mode") == "netplay":
		_draw_net(r)
		return
	if w >= 0:
		var cid: String = r.get("p1", "") if w == 0 else r.get("p2", "")
		UiArt.portrait(self, Data.classes.get(cid, {}), Vector2(400, 520), 520, w == 1)
	UiKit.put(self, RESULT, 46, Vector2(0, BANNER_Y))
	var banner_h := UiKit.size_of(RESULT, 46).y
	if w >= 0:
		var player_won: bool = w == 0 or r.get("mode") == "pvp"
		var idx := 10 if player_won else 9
		var sz := UiKit.size_of(RESULT, idx)
		UiKit.put(self, RESULT, idx, Vector2(floorf((800 - sz.x) / 2.0), BANNER_Y + floorf((banner_h - sz.y) / 2.0)))
	else:
		UiKit.title_text(self, Vector2(0, BANNER_Y + (banner_h - 24) / 2.0), "平局", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	if not lad.is_empty():
		_draw_ladder()
		return
	var c := UiKit.window(self, WIN, "对局结果")
	for i in rows.size():
		var p := c.position + Vector2(20 + (i % 2) * 260, 4 + (i / 2) * 26)
		UiKit.text(self, p, rows[i][0], "hint", 12)
		UiKit.text(self, p + Vector2(60, 0), rows[i][1], "accent", 12)
	var by := c.position.y + 66
	UiKit.button(self, Rect2(c.position.x + 20, by, 150, 23), items[0]["text"], state_of(0), "primary", time)
	UiKit.button(self, Rect2(c.position.x + 190, by + 1, 150, 20), items[1]["text"], state_of(1), "secondary", time)
	UiKit.button(self, Rect2(c.position.x + 360, by + 1, 148, 20), items[2]["text"], state_of(2), "secondary", time)


## 死亡之塔结算：玩家立绘 + 横幅（通关 = 胜利图、倒下 = 失败图、离开 = 文字）+ 结算窗口。
func _draw_tower(r: Dictionary) -> void:
	UiArt.portrait(self, Data.classes.get(String(r.get("p1", "")), {}), Vector2(400, 520), 520, false)
	UiKit.put(self, RESULT, 46, Vector2(0, BANNER_Y))
	var banner_h := UiKit.size_of(RESULT, 46).y
	var res := String(tower.get("result", ""))
	if res == "quit":
		UiKit.title_text(self, Vector2(0, BANNER_Y + (banner_h - 24) / 2.0), "离开死亡之塔", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	else:
		var idx := 10 if res == "clear" else 9
		var sz := UiKit.size_of(RESULT, idx)
		UiKit.put(self, RESULT, idx, Vector2(floorf((800 - sz.x) / 2.0), BANNER_Y + floorf((banner_h - sz.y) / 2.0)))
	var c := UiKit.window(self, TOWER_WIN, "死亡之塔结算")
	for i in rows.size():
		var p := c.position + Vector2(20 + (i % 2) * 260, 4 + (i / 2) * 22)
		UiKit.text(self, p, rows[i][0], "hint", 12)
		UiKit.text(self, p + Vector2(40, 0), rows[i][1], "awaken" if i == 4 and tower.get("records", {}).get("new_best", false) else "accent", 12)
	var nf: Array = tower.get("records", {}).get("new_floor_best", [])
	if not nf.is_empty():
		UiKit.text(self, c.position + Vector2(20, 72), "刷新单层最快用时：第 %s 层" % ", ".join(nf.map(func(x): return str(x))), "hint", 12)
	var by := c.end.y - 24
	UiKit.button(self, Rect2(c.position.x + 20, by, 150, 23), items[0]["text"], state_of(0), "primary", time)
	UiKit.button(self, Rect2(c.position.x + 190, by + 1, 150, 20), items[1]["text"], state_of(1), "secondary", time)
	UiKit.button(self, Rect2(c.position.x + 360, by + 1, 148, 20), items[2]["text"], state_of(2), "secondary", time)


## 联机结算：本机玩家立绘；横幅 = 胜利 / 失败图（本机视角），平局 / 无效局用文字；窗口“联机对战结果”。
func _draw_net(r: Dictionary) -> void:
	var side := int(net.get("side", 0))
	var w: int = r.get("winner", -1)
	UiArt.portrait(self, Data.classes.get(String(r.get("p%d" % (side + 1), "")), {}), Vector2(400, 520), 520, false)
	UiKit.put(self, RESULT, 46, Vector2(0, BANNER_Y))
	var banner_h := UiKit.size_of(RESULT, 46).y
	if net.get("valid", false) and w >= 0:
		var idx := 10 if w == side else 9
		var sz := UiKit.size_of(RESULT, idx)
		UiKit.put(self, RESULT, idx, Vector2(floorf((800 - sz.x) / 2.0), BANNER_Y + floorf((banner_h - sz.y) / 2.0)))
	else:
		UiKit.title_text(self, Vector2(0, BANNER_Y + (banner_h - 24) / 2.0), "平局" if net.get("valid", false) else "无效局", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	var c := UiKit.window(self, LADDER_WIN, "联机对战结果")
	for i in rows.size():
		var p := c.position + Vector2(20 + (i % 2) * 260, 4 + (i / 2) * 22)
		UiKit.text(self, p, rows[i][0], "hint", 12)
		UiKit.text(self, p + Vector2(40, 0), rows[i][1], "warn" if rows[i][1].contains("无效局") else "accent", 12)
	if _net_msg != "":
		UiKit.text(self, c.position + Vector2(20, 72), _net_msg, "blue", 12)
	var by := c.end.y - 24
	UiKit.button(self, Rect2(c.position.x + 20, by, 150, 23), items[0]["text"], "disabled" if not _can_rematch() else state_of(0), "primary", time)
	UiKit.button(self, Rect2(c.position.x + 190, by + 1, 150, 20), items[1]["text"], state_of(1), "secondary", time)
	UiKit.button(self, Rect2(c.position.x + 360, by + 1, 148, 20), items[2]["text"], state_of(2), "secondary", time)


## 闯关结算：左半对局信息，右半段位与经验；升段时横幅下弹出原版段位大字。
func _draw_ladder() -> void:
	var c := UiKit.window(self, LADDER_WIN, "闯关结算")
	for i in rows.size():
		var p := c.position + Vector2(10, 4 + i * 20)
		UiKit.text(self, p, rows[i][0], "hint", 12)
		UiKit.text(self, p + Vector2(54, 0), rows[i][1], "accent", 12)
	var x0 := c.position.x + 260.0
	var rank := int(lad["rank_after"])
	var title := int(lad["title_after"])
	UiKit.put(self, Records.RANK_SMALL, Records.rank_small(rank, title), Vector2(x0, c.position.y + 4), 1.0, Color.WHITE, true)
	UiKit.text(self, Vector2(x0 + 44, c.position.y + 4), Records.rank_name(rank, title), "body", 12)
	# 经验条：1 秒内从旧进度涨到新进度（跨档时先涨满）
	var k := clampf((time - 0.3) / 1.0, 0.0, 1.0)
	var pb: Array = lad["progress_before"]
	var pa: Array = lad["progress_after"]
	var f0 := float(pb[0]) / maxf(1.0, float(pb[1]))
	var f1 := float(pa[0]) / maxf(1.0, float(pa[1]))
	var fill := lerpf(f0, f1, k) if int(lad["rank_after"]) == int(lad["rank_before"]) else (lerpf(f0, 1.0, minf(1.0, k * 2.0)) if k < 0.5 else lerpf(0.0, f1, (k - 0.5) * 2.0))
	var bar := Rect2(x0, c.position.y + 24, c.end.x - x0, 9)
	UiKit.stretch(self, UiKit.WC, 297, bar)
	UiKit.stretch(self, UiKit.WC, 298, Rect2(bar.position, Vector2(bar.size.x * clampf(fill, 0.0, 1.0), bar.size.y)))
	var g := int(lad.get("gain", 0))
	var msg := ""
	if lad.get("title_after", 0) > lad.get("title_before", 0):
		msg = "守关成功！"
	elif g > 0:
		msg = "决斗经验 +%d" % int(round(g * k))
	elif g < 0:
		msg = "决斗经验 %d" % g
	elif lad.get("won", false):
		msg = "守关战"
	else:
		msg = "决斗经验 +0"
	UiKit.text(self, Vector2(x0, c.position.y + 38), msg, "accent" if g >= 0 else "warn", 12)
	var y := c.position.y + 56
	if lad.get("promoted", false):
		UiKit.text(self, Vector2(x0, y), "晋级：" + Records.rank_name(rank, title), "awaken", 12)
		y += 18
	if lad.get("demoted", false):
		UiKit.text(self, Vector2(x0, y), "降为 " + Records.rank_name(rank, title), "warn", 12)
		y += 18
	for lv in lad.get("unlocked", []):
		UiKit.text(self, Vector2(x0, y), "解锁 Lv%d 开局！" % int(lv), "accent", 12)
		y += 18
	var by := c.end.y - 24
	UiKit.button(self, Rect2(c.position.x + 10, by, 150, 23), items[0]["text"], state_of(0), "primary", time)
	UiKit.button(self, Rect2(c.position.x + 180, by + 1, 130, 20), items[1]["text"], state_of(1), "secondary", time)
	if lad.get("promoted", false) and time > 1.3:
		_draw_rank_up(rank, title)


## 升段弹出：原版段位大字 2 倍，0.2 秒从 3 倍缩回并淡入；称号叠发光版闪烁。
func _draw_rank_up(rank: int, title: int) -> void:
	var t := time - 1.3
	var k := clampf(t / 0.2, 0.0, 1.0)
	var sc := lerpf(6.0, 2.0, k)
	var art := Records.rank_art(rank, title)
	var sz := UiKit.size_of(Records.RANK_ART, art[0]) * sc
	var c := Vector2(400, 250)
	UiKit.put(self, Records.RANK_ART, art[0], c - sz / 2.0, sc, Color(1, 1, 1, k))
	if art[1] >= 0:
		var gs := UiKit.size_of(Records.RANK_ART, art[1]) * sc
		UiKit.put(self, Records.RANK_ART, art[1], c - gs / 2.0, sc, Color(1, 1, 1, 0.5 + 0.5 * sin(t * 6.0)))
