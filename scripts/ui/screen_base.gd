extends Control
## 界面基类（DESIGN.md §4 / §5）：键盘 / 手柄焦点列表、确认按下反馈、底部操作提示、转场淡入。
## 默认画法 = 大厅背景 + 右侧带标题窗口 + 文字行列表（选中高亮）；子界面覆写 draw_screen() 自己排版。

const PRESS_MS := 80.0         # 确认时按钮“按下”帧停留时间
const FADE_IN := 0.15          # 进入界面黑场淡入（秒）

var items: Array = []          # [{"text": String, "act": Callable, "hint": String, "disabled": bool}]
var sel := 0
var title := ""
var subtitle := ""
var hints: Array = [[["↑", "↓"], "选择"], [["X"], "确认"], [["C"], "返回"]]
var t := 0                     # 帧计数（旧代码用）
var time := 0.0                # 秒（高亮呼吸、闪烁）
var pressing := -1             # 正在显示“按下”帧的项
var _press_left := 0.0

# 默认列表窗口布局（子界面可改）
var win_rect := Rect2(336, 100, 440, 400)
var row_h := 34.0
var list_y := 230.0            # 旧布局参数（未迁移的界面还在用）
var item_h := 42.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(d: float) -> void:
	t += 1
	time += d
	if pressing >= 0:
		_press_left -= d * 1000.0
		if _press_left <= 0.0:
			var i := pressing
			pressing = -1
			if i < items.size():
				var a: Callable = items[i]["act"]
				a.call()
				return
		queue_redraw()
		return
	if not items.is_empty():
		if Inputs.menu("up"):
			sel = (sel - 1 + items.size()) % items.size(); Sfx.play("ui_move")
		if Inputs.menu("down"):
			sel = (sel + 1) % items.size(); Sfx.play("ui_move")
		if Inputs.menu("ok"):
			activate(sel)
			return
		if Inputs.menu("back"):
			Sfx.play("ui_back")
			on_back()
			return
		on_lr()
	queue_redraw()


## 确认某项：播确认音、显示按下帧 80ms 后执行；不可用项播返回音。
func activate(i: int) -> void:
	if i >= items.size():
		return
	if items[i].get("disabled", false):
		Sfx.play("ui_back")
		return
	Sfx.play("ui_ok")
	pressing = i
	_press_left = PRESS_MS


## 组件状态：normal / focus / pressed / disabled。
func state_of(i: int) -> String:
	if i < items.size() and items[i].get("disabled", false):
		return "disabled"
	if i == pressing:
		return "pressed"
	return "focus" if i == sel else "normal"


func on_back() -> void:
	pass


func on_lr() -> void:
	pass


func _draw() -> void:
	draw_screen()
	if not hints.is_empty():
		UiKit.hint_bar(self, hints)
	UiKit.fade(self, clampf(1.0 - time / FADE_IN, 0.0, 1.0))


## 默认：大厅背景 + 标题窗口 + 文字行列表 + 下方说明框。
func draw_screen() -> void:
	UiKit.lobby_bg(self)
	var c := UiKit.window(self, win_rect, title)
	if subtitle != "":
		UiKit.text(self, c.position, subtitle, "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
		c = Rect2(c.position + Vector2(0, 22), c.size - Vector2(0, 22))
	for i in items.size():
		var r := Rect2(c.position.x, c.position.y + i * row_h, c.size.x, row_h - 4)
		if i == sel:
			UiKit.highlight(self, r, time)
		var style := "off" if items[i].get("disabled", false) else ("accent" if i == sel else "body")
		UiKit.text(self, Vector2(r.position.x, r.position.y + (r.size.y - 12) / 2.0), items[i]["text"], style, 12, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var hint: String = items[sel].get("hint", "") if sel < items.size() else ""
	if hint != "":
		var b := Rect2(win_rect.position.x, win_rect.end.y + 14, win_rect.size.x, 40)
		UiKit.info_box(self, b)
		UiKit.text(self, b.position + Vector2(16, 14), hint, "body", 12)
	draw_extra()


func draw_extra() -> void:
	pass


# ---- 旧接口（逐步淘汰）：子界面里还在用的文字 / 背景
func draw_bg() -> void:
	UiKit.lobby_bg(self)


func text(pos: Vector2, s: String, size := 20, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := Data.ui_font()
	draw_string_outline(f, pos, s, align, width, size, 4, Color(0, 0, 0, 0.85))
	draw_string(f, pos, s, align, width, size, col)
