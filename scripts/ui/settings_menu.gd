extends "res://scripts/ui/screen_base.gd"
## 设置（DESIGN.md §6.6）：大厅背景 + “设置”窗口。数值行 ◀ 值 ▶（← → 调整）、判定框开关、
## 键位设置（主按钮）、返回（次按钮），下方说明框。窗口倍数只在切换该项时 apply_window（会居中）。

const SCALES := [1.0, 1.25, 1.5, 2.0]
const WIN := Rect2(336, 40, 440, 500)
const ROW_H := 40.0
const LABELS := {"master": "主音量", "music": "音乐", "sfx": "音效", "scale": "窗口", "rounds": "对局规则"}


func _ready() -> void:
	super._ready()
	title = "设置"
	items = [
		{"key": "master", "hint": "← → 调整主音量", "act": func(): pass},
		{"key": "music", "hint": "← → 调整音乐音量", "act": func(): pass},
		{"key": "sfx", "hint": "← → 调整音效音量", "act": func(): pass},
		{"key": "scale", "hint": "← → 切换窗口倍数 / 全屏（切换时窗口回到屏幕中央）；任何界面按 Ctrl+⌘+F 也能切换全屏", "act": func(): pass},
		{"key": "rounds", "hint": "← → 切换；原版普通决斗为单局 180 秒", "act": func(): pass},
		{"key": "boxes", "hint": "调试用：对战中显示攻击框 / 受击框", "act": func(): _toggle_boxes()},
		{"key": "keybind", "hint": "键盘三套方案：单人、双人 P1、双人 P2", "act": func(): Game.goto("keybind")},
		{"key": "back", "hint": "保存并返回主菜单", "act": func(): on_back()},
	]
	hints = [[["↑", "↓"], "选择"], [["←", "→"], "调整"], [["X"], "确认"], [["C"], "返回"]]


func _toggle_boxes() -> void:
	Settings.show_boxes = not Settings.show_boxes


func _value(key: String) -> String:
	match key:
		"master": return "%d%%" % roundi(Settings.master_vol * 100)
		"music": return "%d%%" % roundi(Settings.music_vol * 100)
		"sfx": return "%d%%" % roundi(Settings.sfx_vol * 100)
		"scale": return "全屏" if Settings.fullscreen else "%sx" % str(Settings.window_scale)
		"rounds": return "单局（原版）" if Settings.rounds_to_win == 1 else "3 局 2 胜"
	return ""


func on_lr() -> void:
	var d := 0
	if Inputs.menu("left"): d = -1
	if Inputs.menu("right"): d = 1
	if d == 0:
		return
	var key: String = items[sel].get("key", "")
	if not key in ["master", "music", "sfx", "scale", "rounds", "boxes"]:
		return
	Sfx.play("ui_move")
	match key:
		"master": Settings.master_vol = clamp(Settings.master_vol + d * 0.1, 0.0, 1.0)
		"music": Settings.music_vol = clamp(Settings.music_vol + d * 0.1, 0.0, 1.0)
		"sfx": Settings.sfx_vol = clamp(Settings.sfx_vol + d * 0.1, 0.0, 1.0)
		"scale":
			var opts := SCALES.size() + 1
			var cur := SCALES.size() if Settings.fullscreen else maxi(0, SCALES.find(Settings.window_scale))
			cur = (cur + d + opts) % opts
			Settings.fullscreen = cur == SCALES.size()
			if not Settings.fullscreen:
				Settings.window_scale = SCALES[cur]
			Settings.apply_window()   # 只有切换窗口倍数才动窗口（会居中）
		"boxes": Settings.show_boxes = not Settings.show_boxes
		"rounds": Settings.rounds_to_win = 2 if Settings.rounds_to_win == 1 else 1
	Sfx.apply_volumes()


func on_back() -> void:
	Settings.save_settings()
	Game.goto("menu")


func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	var c := UiKit.window(self, WIN, title)
	UiKit.panel(self, Rect2(c.position, Vector2(c.size.x, 300)))
	for i in 6:
		var key: String = items[i]["key"]
		var r := Rect2(c.position.x + 8, c.position.y + 10 + i * ROW_H, c.size.x - 16, 36)
		if key == "boxes":
			UiKit.check_row(self, r, "显示判定框", Settings.show_boxes, i == sel, time)
		else:
			UiKit.value_row(self, r, LABELS[key], _value(key), i == sel, time)
			UiKit.stretch(self, UiKit.WC, 70, Rect2(c.position.x + 20, r.end.y + 1, c.size.x - 40, 1))
	var y2 := c.position.y + 320
	UiKit.button(self, Rect2(c.position.x + 40, y2 + 10, 150, 23), "键位设置", state_of(6), "primary", time)
	UiKit.button(self, Rect2(c.end.x - 190, y2 + 12, 150, 20), "返回", state_of(7), "secondary", time)
	var b := Rect2(c.position.x, y2 + 60, c.size.x, 44)
	UiKit.info_box(self, b)
	UiKit.text(self, b.position + Vector2(14, 16), items[sel].get("hint", ""), "hint", 12)
