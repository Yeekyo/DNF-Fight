extends "res://scripts/ui/screen_base.gd"
## 死亡之塔界面（DESIGN.md §6.15）：背景 = 原版塔底图 map/cutscene/towerofdeath 压暗。
## 左“挑战记录”窗口：最高到达层、通关 / 挑战 / 死亡次数、击败数、起始楼层选择（◀ 第 N 层 ▶，按该职业历史最高段位解锁，
##   未解锁显示需要的段位 + 原版段位小图标）、规则说明。
## 右“楼层预览”窗口：起始层的剧情图（缩小）、楼层类型、敌人名单（APC 原名 · 转职 · 原等级 / 随机 APC 预算），
##   一期未开放的层（怪物 / 混合层）用次要色写“二期开放”。实际开始层与所选不同时注明。
## 焦点两行：起始楼层（← → 切换）/ 按钮（开始挑战 / 更换职业 / 返回，← → 切换）；↑↓ 换行。

const BG := "map/cutscene/towerofdeath"
const LEFT := Rect2(24, 76, 360, 432)
const RIGHT := Rect2(404, 76, 372, 432)
const BTN_Y := 530.0
const TYPE_NAME := {"apc": "APC 楼层", "monster": "怪物楼层（二期开放）", "mixed": "怪物 + APC（二期开放）"}

var cid := ""
var run: TowerRun
var opts: Array = []
var opt_i := 0
var row := 1           # 0 起始楼层 / 1 按钮


func _ready() -> void:
	super._ready()
	cid = String(Game.match_cfg.get("p1", Data.class_order[0]))
	Game.match_cfg["mode"] = "tower"
	var lvs := Records.unlocked_levels(cid)
	if not int(Game.match_cfg.get("p1_level", 42)) in lvs:
		Game.match_cfg["p1_level"] = int(lvs[-1])
	run = TowerRun.load_default()
	opts = run.start_options(int(Records.cls(cid)["best_rank"]))
	opt_i = 0
	for i in opts.size():   # 默认选上次的起始层（仍解锁时）
		if int(opts[i]["floor"]) == int(Game.match_cfg.get("tower_start", 1)) and opts[i]["unlocked"]:
			opt_i = i
	items = [
		{"text": "开始挑战", "act": func(): _start()},
		{"text": "更换职业", "act": func(): Game.goto("select")},
		{"text": "返回", "act": func(): Game.goto("menu")},
	]
	_update_items()
	Sfx.music("characterselectstage")


func _cur() -> Dictionary:
	return opts[opt_i] if opt_i < opts.size() else {"floor": 1, "need_rank": 0, "unlocked": true, "start": run.first_open_from(1)}


func _update_items() -> void:
	var o := _cur()
	items[0]["disabled"] = not o["unlocked"] or int(o["start"]) < 0 or not run.is_ready()
	hints = [[["↑", "↓"], "切换行"], [["←", "→"], "起始楼层" if row == 0 else "选择"], [["X"], "确认"], [["C"], "返回"]]


func _process(d: float) -> void:
	if pressing >= 0:
		super._process(d)
		return
	t += 1
	time += d
	if Inputs.menu("up") or Inputs.menu("down"):
		row = 1 - row
		Sfx.play("ui_move")
	var dx := (1 if Inputs.menu("right") else 0) - (1 if Inputs.menu("left") else 0)
	if dx != 0:
		Sfx.play("ui_move")
		if row == 0:
			opt_i = (opt_i + dx + opts.size()) % maxi(1, opts.size())
		else:
			sel = (sel + dx + items.size()) % items.size()
	_update_items()
	if Inputs.menu("ok"):
		if row == 0:
			row = 1
			sel = 0
			Sfx.play("ui_move")
		else:
			activate(sel)
		return
	if Inputs.menu("back"):
		Sfx.play("ui_back")
		Game.goto("menu")
		return
	queue_redraw()


func state_of(i: int) -> String:
	if row != 1 and i == sel and not items[i].get("disabled", false):
		return "normal"
	return super.state_of(i)


func _start() -> void:
	Game.match_cfg["tower_start"] = int(_cur()["floor"])
	Game.match_cfg["p2"] = Game.match_cfg.get("p2", cid)
	Game.goto("tower_battle")


func draw_screen() -> void:
	draw_rect(Rect2(0, 0, 800, 600), Color.BLACK)
	UiKit.put(self, BG, 0, Vector2.ZERO)
	UiKit.fade(self, 0.55)
	UiKit.title_text(self, Vector2(14, 8), "死亡之塔", 24)
	var info: Dictionary = Data.classes.get(cid, {})
	UiKit.text(self, Vector2(0, 14), "%s  Lv%d" % [info.get("name", cid), int(Game.match_cfg.get("p1_level", 60))], "accent", 12, HORIZONTAL_ALIGNMENT_RIGHT, 786)
	_draw_record()
	_draw_preview()
	var x := 400.0 - (150 + 20 + 120 + 20 + 100) / 2.0
	UiKit.button(self, Rect2(x, BTN_Y, 150, 23), items[0]["text"], state_of(0), "primary", time)
	UiKit.button(self, Rect2(x + 170, BTN_Y + 1, 120, 20), items[1]["text"], state_of(1), "secondary", time)
	UiKit.button(self, Rect2(x + 310, BTN_Y + 1, 100, 20), items[2]["text"], state_of(2), "secondary", time)


func _draw_record() -> void:
	var c := UiKit.window(self, LEFT, "挑战记录")
	var tw: Dictionary = Records.cls(cid)["tower"]
	var x := c.position.x + 8
	var y := c.position.y + 6
	var best := int(tw["best_floor"])
	UiKit.text(self, Vector2(x, y), "最高到达", "hint", 12)
	UiKit.title_text(self, Vector2(x + 70, y - 6), "第 %d 层" % best if best > 0 else "—", 24)
	y += 34
	var k: Dictionary = tw["kills"]
	UiKit.text(self, Vector2(x, y), "通关 %d 次   挑战 %d 次   倒下 %d 次" % [int(tw["clears"]), int(tw["runs"]), int(tw["deaths"])], "body", 12)
	y += 18
	UiKit.text(self, Vector2(x, y), "累计击败 APC %d   怪物 %d" % [int(k.get("apc", 0)), int(k.get("monster", 0))], "body", 12)
	y += 26
	UiKit.stretch(self, UiKit.WC, 70, Rect2(c.position.x, y, c.size.x, 1))
	y += 10
	var o := _cur()
	UiKit.value_row(self, Rect2(c.position.x + 2, y, c.size.x - 4, 28), "起始楼层", "第 %d 层" % int(o["floor"]), row == 0, time, 120.0)
	y += 34
	if not o["unlocked"]:
		UiKit.text(self, Vector2(x, y), "需要历史最高段位 %s" % Records.rank_name(int(o["need_rank"])), "warn", 12)
		UiKit.put(self, Records.RANK_SMALL, Records.rank_small(int(o["need_rank"])), Vector2(c.end.x - 48, y - 2), 1.0, Color.WHITE, true)
	elif int(o["start"]) < 0:
		UiKit.text(self, Vector2(x, y), "之后没有开放的楼层", "warn", 12)
	elif int(o["start"]) != int(o["floor"]):
		UiKit.text(self, Vector2(x, y), "第 %d 层起是怪物层（二期开放），从第 %d 层开始" % [int(o["floor"]), int(o["start"])], "hint", 12)
	else:
		UiKit.text(self, Vector2(x, y), "已解锁", "accent", 12)
	y += 26
	UiKit.stretch(self, UiKit.WC, 70, Rect2(c.position.x, y, c.size.x, 1))
	y += 10
	var rules := "· 一期开放 %d 层纯 APC 楼层，怪物层与混合层跳过（二期开放）。\n· HP / MP / 冷却跨层继承，每通关一层按原版回复表恢复，41 层起不再恢复。\n· 倒下即挑战结束，不限时；通关后走到右侧楼梯上楼。\n· 起始楼层按该职业历史最高段位解锁（11 层 1 段 / 21 层 6 段 / 31 层至尊 1 / 41 层至尊 6）。" % run.open_floors().size()
	UiKit.paragraph(self, Rect2(x, y, c.size.x - 16, c.end.y - y), rules, "hint", 12, 17.0)


func _draw_preview() -> void:
	var o := _cur()
	var n := int(o["start"]) if int(o["start"]) > 0 else int(o["floor"])
	var c := UiKit.window(self, RIGHT, "第 %d 层" % n)
	var f: Dictionary = run.floors.get(n, {})
	var y := c.position.y + 4
	UiKit.panel(self, Rect2(c.position, Vector2(c.size.x, 112)))
	var story := String(f.get("story", ""))
	if story != "":
		var sz := UiKit.size_of(story, 0)
		var sc := minf((c.size.x - 12) / maxf(1.0, sz.x), 100.0 / maxf(1.0, sz.y))
		UiKit.put(self, story, 0, Vector2(c.position.x + (c.size.x - sz.x * sc) / 2.0, y + (104 - sz.y * sc) / 2.0), sc)
	else:
		UiKit.title_text(self, Vector2(c.position.x, y + 40), "死亡之塔  第 %d 层" % n, 24, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
	y += 120
	UiKit.text(self, Vector2(c.position.x + 4, y), TYPE_NAME.get(String(f.get("type", "")), ""), "accent", 12)
	y += 22
	for e in run.fixed_apcs(n):
		var a: Dictionary = run.pool.get(str(int(e["id"])), {})
		var cname := String(Data.classes.get(String(a.get("cid", "")), {}).get("name", ""))
		UiKit.text(self, Vector2(c.position.x + 4, y), "%s · %s · Lv%d" % [a.get("name", "?"), cname, int(a.get("level", 0))], "body", 12)
		y += 18
	var b := run.random_budget(n)
	if b > 0:
		UiKit.text(self, Vector2(c.position.x + 4, y), "随机 APC：%d 点（同时最多 %d 人）" % [b, f.get("random", {}).get("spawns", []).size()], "body", 12)
		y += 18
	y += 8
	UiKit.stretch(self, UiKit.WC, 70, Rect2(c.position.x, y, c.size.x, 1))
	y += 10
	# 之后几层（开放 / 未开放）
	UiKit.text(self, Vector2(c.position.x + 4, y), "之后的楼层", "hint", 12)
	y += 20
	var k := n + 1
	var shown := 0
	while shown < 6 and run.floors.has(k):
		var ff: Dictionary = run.floors[k]
		var open := run.is_open(k)
		var label := "第 %d 层  %s" % [k, TYPE_NAME.get(String(ff.get("type", "")), "")]
		UiKit.text(self, Vector2(c.position.x + 4, y), label, "body" if open else "off", 12)
		y += 18
		k += 1
		shown += 1
