extends "res://scripts/ui/screen_base.gd"
## 闯关模式 · 段位界面（需求 C，DESIGN.md §6.12）：对战前流程背景（转职界面底图）。
## 左“段位”窗口：原版段位大字（pvprank，2 倍）+ 决斗经验条 + 闯关战绩 + 开局等级解锁；至尊 10 后显示守关战。
## 右“下一场对手”窗口：转职立绘、职业 / 等级 / AI 难度、地图缩略图（Records.next_opponent，按段位生成并保存）。
## 底部按钮横排：开始挑战 / 更换职业 / 返回（← → 切换）。

const LEFT := Rect2(24, 76, 360, 432)
const RIGHT := Rect2(404, 76, 372, 432)
const BTN_Y := 530.0

var cid := ""


func _ready() -> void:
	super._ready()
	cid = String(Game.match_cfg.get("p1", Data.class_order[0]))
	Game.match_cfg["mode"] = "ladder"
	var lvs := Records.unlocked_levels(cid)
	if not int(Game.match_cfg.get("p1_level", 42)) in lvs:
		Game.match_cfg["p1_level"] = int(lvs[-1])
	items = [
		{"text": "开始挑战", "act": func(): _start()},
		{"text": "更换职业", "act": func(): Game.goto("select")},
		{"text": "返回", "act": func(): Game.goto("menu")},
	]
	hints = [[["←", "→"], "选择"], [["X"], "确认"], [["C"], "返回"]]
	Records.next_opponent(cid)
	Sfx.music("characterselectstage")


func on_lr() -> void:
	var d := (1 if Inputs.menu("right") else 0) - (1 if Inputs.menu("left") else 0)
	if d != 0:
		sel = (sel + d + items.size()) % items.size()
		Sfx.play("ui_move")


func on_back() -> void:
	Game.goto("menu")


func _start() -> void:
	var n := Records.next_opponent(cid)
	Game.match_cfg["p2"] = n["class"]
	Game.match_cfg["p2_level"] = int(n["level"])
	Game.match_cfg["p2_weapon"] = String(n.get("weapon", ""))
	Game.match_cfg["difficulty"] = n["difficulty"]
	Game.match_cfg["stage"] = int(n["stage"])
	Game.goto("versus")


func draw_screen() -> void:
	UiKit.prep_bg(self)
	UiKit.title_text(self, Vector2(14, 8), "闯关模式", 24)
	var info: Dictionary = Data.classes.get(cid, {})
	var tag := "%s  Lv%d" % [info.get("name", cid), int(Game.match_cfg.get("p1_level", 42))]
	UiKit.text(self, Vector2(0, 14), tag, "accent", 12, HORIZONTAL_ALIGNMENT_RIGHT, 786)
	_draw_rank()
	_draw_opponent()
	var x := 400.0 - (150 + 20 + 120 + 20 + 100) / 2.0
	UiKit.button(self, Rect2(x, BTN_Y, 150, 23), items[0]["text"], state_of(0), "primary", time)
	UiKit.button(self, Rect2(x + 170, BTN_Y + 1, 120, 20), items[1]["text"], state_of(1), "secondary", time)
	UiKit.button(self, Rect2(x + 310, BTN_Y + 1, 100, 20), items[2]["text"], state_of(2), "secondary", time)


func _draw_rank() -> void:
	var c := UiKit.window(self, LEFT, "段位")
	var rc := Records.cls(cid)
	var rank := int(rc["rank"])
	var title := int(rc["title"])
	# 原版段位大字（2 倍），称号用发光版
	var art := Records.rank_art(rank, title)
	var idx: int = art[1] if art[1] >= 0 else art[0]
	var sz := UiKit.size_of(Records.RANK_ART, idx) * 2.0
	UiKit.put(self, Records.RANK_ART, idx, Vector2(c.position.x + (c.size.x - sz.x) / 2.0, c.position.y + 8), 2.0)
	var y := c.position.y + 104
	# 决斗经验条（windowcommon 297 底 / 298 填充，横向拉伸）
	var pr := Records.progress(cid)
	var k := clampf(float(pr[0]) / maxf(1.0, float(pr[1])), 0.0, 1.0)
	var bar := Rect2(c.position.x + 8, y, c.size.x - 16, 9)
	UiKit.stretch(self, UiKit.WC, 297, bar)
	UiKit.stretch(self, UiKit.WC, 298, Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)))
	y += 16
	if rank >= Records.MAX_RANK:
		UiKit.text(self, Vector2(c.position.x + 8, y), "决斗经验 %d（已满）" % int(rc["exp"]), "hint", 12)
	else:
		var need := int(ceil(float(pr[1] - pr[0]) / float(Records.base_gain(rank))))
		UiKit.text(self, Vector2(c.position.x + 8, y), "决斗经验 %d / %d" % [int(rc["exp"]), int(Records.thresholds[rank + 1])], "hint", 12)
		UiKit.text(self, Vector2(c.position.x + 8, y + 18), "距 %s 约 %d 胜" % [Records.rank_name(rank + 1), need], "accent", 12)
	y += 44
	UiKit.stretch(self, UiKit.WC, 70, Rect2(c.position.x, y, c.size.x, 1))
	y += 10
	var m: Dictionary = rc["modes"]["ladder"]
	UiKit.text(self, Vector2(c.position.x + 8, y), "闯关战绩  %d 胜  %d 负" % [int(m["w"]), int(m["l"])], "body", 12)
	var bonus := Records.streak_bonus(int(m["streak"]) + 1)
	var st := "当前连胜 %d   最高连胜 %d" % [int(m["streak"]), int(m["best_streak"])]
	UiKit.text(self, Vector2(c.position.x + 8, y + 18), st, "body", 12)
	if bonus > 0.0:
		UiKit.text(self, Vector2(c.position.x + 8, y + 36), "下一胜连胜加成 +%d%%" % int(round(bonus * 100)), "accent", 12)
	y += 60
	# 守关战 / 解锁
	if Records.in_gauntlet(cid):
		var titles: Array = Records.cfg.get("gauntlet_titles", [])
		UiKit.text(self, Vector2(c.position.x + 8, y), "守关战：挑战「%s」（%d / %d）" % [titles[title], title, titles.size()], "awaken", 12)
		y += 22
	elif title >= Records.cfg.get("gauntlet_titles", []).size():
		UiKit.text(self, Vector2(c.position.x + 8, y), "已获得最高称号「斗神」", "awaken", 12)
		y += 22
	var unl: Dictionary = Records.cfg.get("unlock_levels", {})
	var lvs := Records.unlocked_levels(cid)
	for lv in Data.levels.get("levels", []):
		var need_rank := int(unl.get(str(lv), 0))
		if need_rank <= 0:
			continue
		var ok := int(lv) in lvs
		var s := "Lv%d 开局（%s）  %s" % [int(lv), Records.rank_name(need_rank), "已解锁" if ok else "未解锁"]
		UiKit.text(self, Vector2(c.position.x + 8, y), s, "body" if ok else "hint", 12)
		y += 18


func _draw_opponent() -> void:
	var c := UiKit.window(self, RIGHT, "下一场对手")
	var n := Records.next_opponent(cid)
	var info: Dictionary = Data.classes.get(String(n["class"]), {})
	UiKit.panel(self, Rect2(c.position, Vector2(c.size.x, 236)))
	# 立绘（裁在面板内：底边对齐面板底）
	var clip := Rect2(c.position + Vector2(2, 2), Vector2(c.size.x - 4, 232))
	_portrait_clipped(info, clip)
	var y := c.position.y + 246
	var diff := AiController.label_for(Data.difficulty, String(n["difficulty"]))   # 连续难度：熟练+ / 熟练++ 等
	UiKit.title_text(self, Vector2(c.position.x + 4, y), String(info.get("name", "")), 24)
	UiKit.text(self, Vector2(c.position.x + 4, y + 32), "Lv%d   AI %s" % [int(n["level"]), diff], "accent", 12)
	var md := Data.map_def(int(n["stage"]))
	var th := int(md.get("thumb", 0))
	var tsz := UiKit.size_of(UiArt.IMG_SMALLMAP, th)
	UiKit.put(self, UiArt.IMG_SMALLMAP, th, Vector2(c.end.x - tsz.x, y))
	UiKit.text(self, Vector2(c.position.x + 4, y + 52), "地图：" + String(md.get("name", "")), "hint", 12)


## 转职立绘画进 clip（按高度缩放、水平居中，超出部分裁掉）。
func _portrait_clipped(info: Dictionary, clip: Rect2) -> void:
	var pt: Dictionary = info.get("portrait", {})
	var f := Res.frame(String(pt.get("img", UiArt.IMG_CLASS)), int(pt.get("idx", -1)))
	if f.is_empty():
		return
	var r: Rect2 = f["region"]
	var sc := clip.size.y * 1.35 / r.size.y   # 放大一些，取上半身
	var w := r.size.x * sc
	var dst := Rect2(Vector2(clip.get_center().x - w / 2.0, clip.position.y), Vector2(w, clip.size.y))
	# 源区域：取立绘上部对应 clip 高度的部分，并裁到 clip 宽度
	var src_h := clip.size.y / sc
	var src := Rect2(r.position, Vector2(r.size.x, src_h))
	var x0 := maxf(dst.position.x, clip.position.x)
	var x1 := minf(dst.end.x, clip.end.x)
	var sx0 := r.position.x + (x0 - dst.position.x) / sc
	var sw := (x1 - x0) / sc
	draw_texture_rect_region(f["tex"], Rect2(Vector2(x0, clip.position.y), Vector2(x1 - x0, clip.size.y)),
		Rect2(Vector2(sx0, src.position.y), Vector2(sw, src_h)))
