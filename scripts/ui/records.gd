extends "res://scripts/ui/screen_base.gd"
## 战绩（需求 C，DESIGN.md §6.13）：大厅背景 + 右侧“战绩”窗口，4 个职业各一块金线面板：
## 头像、职业名、当前段位原版大字（称号用发光版）、最高段位小图标、闯关 / 人机 / 双人胜负与连胜。只读，C 返回。
## 职业超过 4 个时 ↑↓ 滚动（每屏 4 个），窗口右下显示“n-m / 总数”。
## 窗口上方两个分页签（←→ 切换）：职业战绩 / 联机战绩。联机页 = “联机总计”面板 + 有联机记录的职业（每屏 3 个），
## 数据在 Records.data.netplay 与各职业 netplay 段（胜 / 负 / 平 / 无效局，不计段位）；没有记录时显示“暂无联机记录”。

const WIN := Rect2(336, 56, 440, 492)
const ROW_H := 104.0
const ROWS := 4

const TABS := ["职业战绩", "联机战绩"]
const TAB_W := 96.0

var top := 0
var tab := 0


func _ready() -> void:
	super._ready()
	hints = [[["←", "→"], "切换"], [["↑", "↓"], "滚动"], [["C"], "返回"]]
	Sfx.music("intro")


func _process(d: float) -> void:
	t += 1
	time += d
	var dx := (1 if Inputs.menu("right") else 0) - (1 if Inputs.menu("left") else 0)
	if dx != 0:
		tab = (tab + dx + TABS.size()) % TABS.size()
		top = 0
		Sfx.play("ui_move")
	var n := _list().size()
	var rows := _rows()
	if Inputs.menu("up") and top > 0:
		top -= 1; Sfx.play("ui_move")
	if Inputs.menu("down") and top + rows < n:
		top += 1; Sfx.play("ui_move")
	if Inputs.menu("back") or Inputs.menu("ok"):
		Sfx.play("ui_back")
		Game.goto("menu")
		return
	queue_redraw()


## 当前页的职业列表：职业页 = 全部；联机页 = 有联机记录的职业。
func _list() -> Array:
	if tab == 0:
		return Data.class_order
	return Data.class_order.filter(func(cid): return _np_total(Records.cls(cid).get("netplay", {})) > 0)


func _rows() -> int:
	return ROWS if tab == 0 else ROWS - 1


static func _np_total(np: Dictionary) -> int:
	return int(np.get("w", 0)) + int(np.get("l", 0)) + int(np.get("d", 0)) + int(np.get("invalid", 0))


func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	for i in TABS.size():   # 分页签：窗口标题栏上方
		UiKit.tab(self, Rect2(WIN.position.x + 4 + i * (TAB_W + 2), WIN.position.y - 34, TAB_W, 20), TABS[i], "selected" if i == tab else "normal")
	var c := UiKit.window(self, WIN, "战绩")
	var list := _list()
	var rows := _rows()
	var y0 := 0.0
	if tab == 1:
		_draw_np_total(Rect2(c.position, Vector2(c.size.x, ROW_H - 6)))
		y0 = ROW_H
		if list.is_empty():
			UiKit.text(self, c.position + Vector2(0, ROW_H + 40), "暂无联机记录", "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
	for k in mini(rows, list.size() - top):
		var r := Rect2(c.position + Vector2(0, y0 + k * ROW_H), Vector2(c.size.x, ROW_H - 6))
		if tab == 0:
			_draw_row(list[top + k], r)
		else:
			_draw_np_row(list[top + k], r)
	if list.size() > rows:
		UiKit.text(self, Vector2(WIN.end.x - 96, WIN.end.y - 18), "%d-%d / %d" % [top + 1, mini(top + rows, list.size()), list.size()], "hint", 12, HORIZONTAL_ALIGNMENT_RIGHT, 80)


## 一行“N 胜 N 负 N 平  无效 N”（平局、无效局为 0 时省略）+ 胜率（有效局里胜的比例）。
static func _np_line(np: Dictionary) -> Array:
	var w := int(np.get("w", 0))
	var l := int(np.get("l", 0))
	var d := int(np.get("d", 0))
	var inv := int(np.get("invalid", 0))
	var line := "%d 胜 %d 负" % [w, l]
	if d > 0:
		line += " %d 平" % d
	if inv > 0:
		line += "  无效 %d" % inv
	var valid := w + l + d
	var rate := "胜率 %d%%" % int(round(100.0 * w / valid)) if valid > 0 else "胜率 —"
	return [line, rate]


func _draw_np_total(r: Rect2) -> void:
	UiKit.panel(self, r)
	var np: Dictionary = Records.data.get("netplay", {})
	UiKit.text(self, r.position + Vector2(12, 10), "联机总计", "accent", 12)
	var lr := _np_line(np)
	UiKit.text(self, r.position + Vector2(12, 34), lr[0], "body", 12)
	UiKit.text(self, r.position + Vector2(12, 56), lr[1], "body", 12)
	UiKit.text(self, r.position + Vector2(12, 78), "局域网对战，不计段位；无效局 = 超时 / 掉线 / 不同步", "hint", 12)


func _draw_np_row(cid: String, r: Rect2) -> void:
	UiKit.panel(self, r)
	var info: Dictionary = Data.classes.get(cid, {})
	var face := Rect2(r.position + Vector2(8, 8), Vector2(40, 40))
	draw_rect(face.grow(1), Color(0, 0, 0, 0.9))
	UiArt.portrait_head(self, info, face)
	UiKit.text(self, r.position + Vector2(8, 54), String(info.get("name", cid)), "body", 12)
	var lr := _np_line(Records.cls(cid).get("netplay", {}))
	UiKit.text(self, r.position + Vector2(62, 14), "联机  " + String(lr[0]), "body", 12)
	UiKit.text(self, r.position + Vector2(62, 36), String(lr[1]), "hint", 12)


func _draw_row(cid: String, r: Rect2) -> void:
	UiKit.panel(self, r)
	var info: Dictionary = Data.classes.get(cid, {})
	var rc := Records.cls(cid)
	var rank := int(rc["rank"])
	var title := int(rc["title"])
	var face := Rect2(r.position + Vector2(8, 8), Vector2(40, 40))
	draw_rect(face.grow(1), Color(0, 0, 0, 0.9))
	UiArt.portrait_head(self, info, face)
	UiKit.text(self, r.position + Vector2(8, 54), String(info.get("name", cid)), "body", 12)
	# 当前段位大字（称号 = 发光版）
	var art := Records.rank_art(rank, title)
	var idx: int = art[1] if art[1] >= 0 else art[0]
	UiKit.put(self, Records.RANK_ART, idx, r.position + Vector2(60, 6))
	var best := int(rc["best_rank"])
	UiKit.text(self, r.position + Vector2(62, 54), "最高", "hint", 12)
	UiKit.put(self, Records.RANK_SMALL, Records.rank_small(best, title), r.position + Vector2(92, 53), 1.0, Color.WHITE, true)
	var pr := Records.progress(cid)
	var bar := Rect2(r.position + Vector2(62, 74), Vector2(110, 7))
	UiKit.stretch(self, UiKit.WC, 297, bar)
	UiKit.stretch(self, UiKit.WC, 298, Rect2(bar.position, Vector2(bar.size.x * clampf(float(pr[0]) / maxf(1.0, float(pr[1])), 0.0, 1.0), bar.size.y)))
	# 各模式胜负
	var x := r.position.x + 196
	var y := r.position.y + 8
	for m in [["ladder", "闯关"], ["pve", "人机"], ["pvp", "双人"]]:
		var s: Dictionary = rc["modes"][m[0]]
		var line := "%s  %d 胜 %d 负" % [m[1], int(s["w"]), int(s["l"])]
		if int(s.get("d", 0)) > 0:
			line += " %d 平" % int(s["d"])
		UiKit.text(self, Vector2(x, y), line, "body", 12)
		UiKit.text(self, Vector2(x + 132, y), "连胜 %d / %d" % [int(s["streak"]), int(s["best_streak"])], "hint", 12)
		y += 22
	if title > 0:
		UiKit.text(self, Vector2(x, y + 2), "称号「%s」" % Records.rank_name(rank, title), "awaken", 12)
