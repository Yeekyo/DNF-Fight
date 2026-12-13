extends "res://scripts/ui/screen_base.gd"
## 选择决斗场地图（DESIGN.md §6.4）：对战前背景 + “选择地图”窗口 + 4×3 原版缩略图网格。
## 缩略图 interface/pvp/smallselectmap（帧号 = data/maps.json 的 thumb，0 = 随机）自带原版地图名和人数，不再另写字。
## ← → ↑ ↓ 选择，确认进入 VS。

const COLS := 4
const WIN := Rect2(16, 64, 768, 456)
const CELL := Vector2(176, 112)
const ARROW_FLASH := 0.15      # 左右键按下后大箭头显示焦点帧的时长（秒）

var cells: Array = []   # [地图序号，-1 = 随机]
var _arrow := [0.0, 0.0]


func _ready() -> void:
	super._ready()
	title = "选择地图"
	for i in Data.maps.size():
		cells.append(i)
	cells.append(-1)
	sel = clampi(int(Game.match_cfg.get("stage", 0)), 0, cells.size() - 1)
	hints = [[["↑", "↓", "←", "→"], "选择"], [["X"], "确认"], [["C"], "返回"]]
	Sfx.music("characterselectstage")


func _process(d: float) -> void:
	t += 1
	time += d
	_arrow[0] = maxf(0.0, _arrow[0] - d)
	_arrow[1] = maxf(0.0, _arrow[1] - d)
	if pressing >= 0:
		_press_left -= d * 1000.0
		if _press_left <= 0.0:
			pressing = -1
			var i: int = cells[sel]
			Game.match_cfg["stage"] = i if i >= 0 else randi() % Data.maps.size()
			Game.goto("versus")
			return
		queue_redraw()
		return
	var n := cells.size()
	var dd := 0
	if Inputs.menu("left"):
		dd = -1; _arrow[0] = ARROW_FLASH
	if Inputs.menu("right"):
		dd = 1; _arrow[1] = ARROW_FLASH
	if Inputs.menu("up"): dd = -COLS
	if Inputs.menu("down"): dd = COLS
	if dd != 0:
		sel = clampi(sel + dd, 0, n - 1)
		Sfx.play("ui_move")
	if Inputs.menu("ok"):
		Sfx.play("ui_ok")
		pressing = sel
		_press_left = PRESS_MS
		return
	if Inputs.menu("back"):
		Sfx.play("ui_back")
		Game.goto("select")
		return
	queue_redraw()


func draw_screen() -> void:
	UiKit.prep_bg(self)
	var c := UiKit.window(self, WIN, title)
	var gx := c.position.x + floorf((c.size.x - COLS * CELL.x) / 2.0)
	for k in cells.size():
		var p := Vector2(gx + (k % COLS) * CELL.x, c.position.y + 4 + (k / COLS) * CELL.y)
		if k == sel:   # 高亮是不透明底：先画、外扩，露出金色光边
			UiKit.highlight(self, Rect2(p - Vector2(2, 4), CELL + Vector2(4, 2)), time)
		UiKit.panel(self, Rect2(p + Vector2(4, 2), CELL - Vector2(8, 8)))
		var i: int = cells[k]
		var thumb := int(Data.maps[i].get("thumb", 0)) if i >= 0 else 0
		var sz := UiKit.size_of(UiArt.IMG_SMALLMAP, thumb)
		if sz == Vector2.ZERO:   # 缺图时退回文字（代码绘制）
			UiKit.text(self, p + Vector2(0, 46), Data.maps[i]["name"] if i >= 0 else "随机", "body", 12, HORIZONTAL_ALIGNMENT_CENTER, CELL.x)
		else:
			UiKit.put(self, UiArt.IMG_SMALLMAP, thumb, p + Vector2(floorf((CELL.x - sz.x) / 2.0), 8))
	# 两侧大翻页箭头（windowcommon 149~152 左 / 153~156 右：常态 / 焦点）
	UiKit.put(self, UiKit.WC, 150 if _arrow[0] > 0.0 else 149, Vector2(26, 280))
	UiKit.put(self, UiKit.WC, 154 if _arrow[1] > 0.0 else 153, Vector2(750, 280))
