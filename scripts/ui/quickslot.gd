extends "res://scripts/ui/screen_base.gd"
## 快捷栏设置（需求 R-2 调整，DESIGN.md §6.11）：上半 MovelistView（左技能列表、右技能详情），下半 12 格快捷栏窗口。
## 焦点行：0 职业分页签（←→ 切职业）、1 技能列表（↑↓ 逐个浏览，←→ 选目标格，X 放入目标格，C 回快捷栏）、
##        2 快捷栏 12 格（←→ 移动）、3 按钮（恢复默认 / 返回）；↑↓ 换行（技能列表行到首 / 末项时才离开）。
## 快捷栏格子上按 X 进入“挑技能”：↑↓ 选技能、X 放入（该技能已在别的格子则互换）、C 取消；格子上按 Z 清空。
## 任何状态下 PageUp / PageDown 与鼠标滚轮滚动技能列表。每次保存后在快捷栏窗口显示约 1.2 秒“已保存”。
## 从主菜单进入时默认打开最近一次对战用过的职业（Game.match_cfg["p1"]）。按职业分别保存，所有模式通用。
## 鼠标（原版技能窗口的拖拽）：从技能列表把图标拖到格子上放入（已在别格则互换），格子之间互拖交换，
## 拖出快捷栏窗口外清空；悬停列表行 / 格子高亮并同步右侧详情；滚轮滚动列表；点按钮执行。
## 每次改动立即保存（Data.save_quickslots，user://quickslots/<cid>.json）。

const VIEW_AT := Vector2(0, 62)            # x 在 _ready 里居中
const BAR := Rect2(30, 458, 740, 100)      # 快捷栏窗口
const SLOT := 36.0                         # 金框物品格（windowcommon 147）
const SLOT_DX := 40.0
const GROUP_GAP := 16.0
const BUTTONS := ["恢复默认", "返回"]

var back_to := "menu"
var view: MovelistView
var slots: Array = []
const ROW_TABS := 0
const ROW_LIST := 1
const ROW_SLOTS := 2
const ROW_BTNS := 3
const ROW_N := 4
const SAVED_SHOW := 1.2          # “已保存”提示显示秒数
var row := ROW_SLOTS
var slot_i := 0
var btn_i := 0
var picking := false
var _z_prev := false
# 鼠标拖拽
const DRAG_PX := 4.0             # 按下后移动超过这么多像素才算拖拽（否则是点击）
var drag_key := ""               # 按下时抓起的技能 key（"" = 没抓东西）
var drag_from := -1              # 来源格子；-1 = 来自技能列表
var dragging := false
var _press_at := Vector2.ZERO
var hover_list := -1             # 鼠标悬停的列表技能序号
var _mouse := Vector2(-1, -1)    # 最近一次鼠标事件的位置（视口 800×600 坐标）
var _saved_at := -100.0          # 最近一次保存的 time（秒）
var _saved_msg := "已保存"
## 撤销：每次保存前把上一次已保存的配置压栈（⌘Z / Ctrl+Z 撤销，最多 UNDO_MAX 步；切换职业时清空）
const UNDO_MAX := 20
var _undo: Array = []
var _last_saved: Array = []
## 拖出快捷栏窗口要超出边框这么多像素再松手才清空（之前一出边框就清空，往上拖偏一点就误清）
const CLEAR_MARGIN := 40.0
var _pg_prev := 0                # PageUp / PageDown 上一帧状态（-1 / 0 / 1）


func setup(params: Dictionary) -> void:
	view = MovelistView.new(params.get("char", _last_class()))
	back_to = params.get("back", "menu")


func _ready() -> void:
	super._ready()
	if view == null:
		view = MovelistView.new(_last_class())
	view.back_label = "撤销"   # 列表窗底部按钮凹槽：放“撤销”（⌘Z 同效），避免露出空的黑框
	_load_class()
	if back_to == "menu":
		Sfx.music("intro")


## 最近一次对战用过的职业（选人界面写进 Game.match_cfg["p1"]）；没有就用第一个职业。
static func _last_class() -> String:
	var c := String(Game.match_cfg.get("p1", ""))
	return c if c in Data.class_order else Data.class_order[0]


func _load_class() -> void:
	slots = Data.quickslots(view.cid)
	_last_saved = slots.duplicate()
	_undo.clear()
	_sync_view()


## 列表 / 详情跟随当前格子里的技能。
func _sync_view() -> void:
	var key: String = slots[slot_i]
	var list := view.skills()
	for i in list.size():
		if String(list[i].get("key", "")) == key:
			view.sel = i
			view.ensure_visible()
			return


func _process(d: float) -> void:
	t += 1
	time += d
	var mod := Input.is_physical_key_pressed(KEY_META) or Input.is_physical_key_pressed(KEY_CTRL)   # ⌘Z / Ctrl+Z 是撤销，不当清空
	var z := not mod and (Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_DELETE))
	var z_pressed := z and not _z_prev
	_z_prev = z
	for a in ["up", "down", "left", "right", "ok", "back"]:   # 键盘 / 手柄操作时取消鼠标悬停
		if Inputs.menu(a):
			hover_list = -1
	_page_input()
	if picking:
		_pick_input()
	else:
		_nav_input(z_pressed)
	view.back_state = "normal" if not _undo.is_empty() else "disabled"
	view.show_cursor = picking or row == ROW_LIST or hover_list >= 0 or (dragging and drag_from < 0)
	view.tab_focus = row == ROW_TABS and not picking
	hints = _hints()
	queue_redraw()


func _nav_input(z_pressed: bool) -> void:
	var n := view.skills().size()
	if row == ROW_LIST:   # 技能列表行：↑↓ 逐个浏览，到首 / 末项再按才换行
		if Inputs.menu("up"):
			if view.sel <= 0:
				row = ROW_TABS
			else:
				view.sel -= 1
				view.ensure_visible()
			Sfx.play("ui_move")
		elif Inputs.menu("down"):
			if view.sel >= n - 1:
				row = ROW_SLOTS
				_sync_view()
			else:
				view.sel += 1
				view.ensure_visible()
			Sfx.play("ui_move")
	else:
		if Inputs.menu("up"):
			row = (row + ROW_N - 1) % ROW_N; Sfx.play("ui_move")
			if row == ROW_LIST:
				view.sel = clampi(view.sel, 0, maxi(0, n - 1))
				view.ensure_visible()
		if Inputs.menu("down"):
			row = (row + 1) % ROW_N; Sfx.play("ui_move")
			if row == ROW_LIST:
				view.sel = clampi(view.sel, 0, maxi(0, n - 1))
				view.ensure_visible()
	var dx := (1 if Inputs.menu("right") else 0) - (1 if Inputs.menu("left") else 0)
	if dx != 0:
		Sfx.play("ui_move")
		match row:
			ROW_TABS:
				var o: Array = Data.class_order
				view.cid = o[(o.find(view.cid) + dx + o.size()) % o.size()]
				view.sel = 0
				view.scroll = 0
				_load_class()
			ROW_LIST:   # 浏览列表时 ←→ 只换目标格，不改列表选中
				slot_i = (slot_i + dx + 12) % 12
			ROW_SLOTS:
				slot_i = (slot_i + dx + 12) % 12
				_sync_view()
			ROW_BTNS:
				btn_i = (btn_i + dx + BUTTONS.size()) % BUTTONS.size()
	if row in [ROW_SLOTS, ROW_LIST] and z_pressed and slots[slot_i] != "":
		slots[slot_i] = ""
		_save("已清空（⌘Z 撤销）")
		Sfx.play("ui_back")
	if Inputs.menu("ok"):
		match row:
			ROW_TABS:
				row = ROW_LIST
				view.ensure_visible()
				Sfx.play("ui_move")
			ROW_LIST:
				if n > 0:
					_place(String(view.skills()[view.sel].get("key", "")), slot_i)
					Sfx.play("ui_ok")
			ROW_SLOTS:
				picking = true
				Sfx.play("ui_ok")
			ROW_BTNS:
				_press_button()
		return
	if Inputs.menu("back"):
		if row == ROW_LIST:   # 技能列表行：C 回到快捷栏行
			row = ROW_SLOTS
			_sync_view()
			Sfx.play("ui_back")
			return
		Sfx.play("ui_back")
		Game.goto(back_to)


## 把技能放进第 target 格（该技能已在别的格子则互换），立即保存。
func _place(key: String, target: int) -> void:
	if key == "":
		return
	var other := slots.find(key)
	if other >= 0 and other != target:
		slots[other] = slots[target]
	slots[target] = key
	_save()


## PageUp / PageDown：任何状态下滚动技能列表一页；在列表行或挑技能时选中也跟着翻页。
func _page_input() -> void:
	var d := (1 if Input.is_physical_key_pressed(KEY_PAGEDOWN) else 0) - (1 if Input.is_physical_key_pressed(KEY_PAGEUP) else 0)
	if d != 0 and d != _pg_prev:
		view.scroll_by(d * MovelistView.ROWS)
		if picking or row == ROW_LIST:
			var n := view.skills().size()
			view.sel = clampi(view.sel + d * MovelistView.ROWS, 0, maxi(0, n - 1))
			view.ensure_visible()
		Sfx.play("ui_move")
	_pg_prev = d


func _pick_input() -> void:
	var n := view.skills().size()
	if Inputs.menu("up") and n > 0:
		view.sel = (view.sel - 1 + n) % n; Sfx.play("ui_move")
		view.ensure_visible()
	if Inputs.menu("down") and n > 0:
		view.sel = (view.sel + 1) % n; Sfx.play("ui_move")
		view.ensure_visible()
	if Inputs.menu("ok") and n > 0:
		_place(String(view.skills()[view.sel].get("key", "")), slot_i)   # 已在别的格子：互换
		picking = false
		Sfx.play("ui_ok")
	elif Inputs.menu("back"):
		picking = false
		_sync_view()
		Sfx.play("ui_back")


func _press_button() -> void:
	Sfx.play("ui_ok")
	if btn_i == 0:
		var before := slots.duplicate()
		Data.reset_quickslots(view.cid)
		_load_class()
		_push_undo(before)
		_saved_msg = "已恢复默认（⌘Z 撤销）"
		_saved_at = time
	else:
		Game.goto(back_to)


func _save(msg := "已保存") -> void:
	if slots != _last_saved:
		_push_undo(_last_saved)
	Data.save_quickslots(view.cid, slots)
	_last_saved = slots.duplicate()
	_saved_msg = msg
	_saved_at = time


func _push_undo(prev: Array) -> void:
	_undo.append(prev.duplicate())
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()


## ⌘Z / Ctrl+Z：撤销上一次改动（放入 / 互换 / 清空 / 拖拽 / 恢复默认）。
func undo() -> bool:
	if _undo.is_empty():
		return false
	slots = _undo.pop_back()
	Data.save_quickslots(view.cid, slots)
	_last_saved = slots.duplicate()
	_saved_msg = "已撤销"
	_saved_at = time
	_sync_view()
	Sfx.play("ui_back")
	return true


func _view_at() -> Vector2:
	return Vector2((800.0 - MovelistView.total_width()) / 2.0, VIEW_AT.y)


func _bar_content() -> Rect2:
	return BAR.grow(-16)   # UiKit.window 无标题时的内容区


func _slot_at(p: Vector2) -> int:
	var c := _bar_content()
	for i in 12:
		if _slot_rect(i, c).has_point(p):
			return i
	return -1


func _button_rect(b: int) -> Rect2:
	var c := _bar_content()
	return Rect2(Vector2(c.end.x - 148.0 + b * 76.0, c.position.y + 24), Vector2(68, 20))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Z \
			and (event.meta_pressed or event.ctrl_pressed):
		undo()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouse:
		return
	var p: Vector2 = (event as InputEventMouse).position
	_mouse = p
	var at := _view_at()
	if event is InputEventMouseMotion:
		if drag_key != "" and not dragging and p.distance_to(_press_at) > DRAG_PX:
			dragging = true
		_hover(p, at)
		return
	var mb := event as InputEventMouseButton
	if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:   # 任何位置、任何状态都滚列表
		view.scroll_by(-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		_hover(p, at)
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	get_viewport().set_input_as_handled()
	if mb.pressed:
		picking = false
		_press_at = p
		dragging = false
		if MovelistView.back_rect(at).has_point(p):   # 列表窗底部“撤销”
			undo()
			drag_key = ""
			return
		var li := view.skill_at(at, p)
		var si := _slot_at(p)
		if li >= 0:
			drag_key = String(view.skills()[li].get("key", ""))
			drag_from = -1
		elif si >= 0 and slots[si] != "":
			drag_key = slots[si]
			drag_from = si
		else:
			drag_key = ""
			for b in BUTTONS.size():
				if _button_rect(b).has_point(p):
					row = ROW_BTNS
					btn_i = b
					_press_button()
		return
	# 松开
	if drag_key == "":
		return
	var target := _slot_at(p)
	if dragging:
		if target >= 0:
			_drop(drag_key, drag_from, target)
		elif drag_from >= 0 and not BAR.grow(CLEAR_MARGIN).has_point(p):   # 拖出快捷栏窗口足够远：清空（可撤销）
			slots[drag_from] = ""
			_save("已清空（⌘Z 撤销）")
			Sfx.play("ui_back")
	elif target >= 0:   # 点击格子 = 键盘选中该格
		row = ROW_SLOTS
		slot_i = target
		_sync_view()
		Sfx.play("ui_move")
	drag_key = ""
	drag_from = -1
	dragging = false


## 放到 target 格：来自列表 = 放入（已在别格则互换）；来自格子 = 两格互换。
func _drop(key: String, from: int, target: int) -> void:
	if from >= 0:
		if from == target:
			return
		var tmp: String = slots[target]
		slots[target] = slots[from]
		slots[from] = tmp
		_save()
	else:
		_place(key, target)
	row = ROW_SLOTS
	slot_i = target
	_sync_view()
	Sfx.play("ui_ok")


## 悬停：列表行同步详情；格子成为当前格。
func _hover(p: Vector2, at: Vector2) -> void:
	hover_list = view.skill_at(at, p)
	if hover_list >= 0:
		view.sel = hover_list
		return
	var si := _slot_at(p)
	if si >= 0 and not picking and (si != slot_i or row != ROW_SLOTS):
		row = ROW_SLOTS
		slot_i = si
		_sync_view()


func _hints() -> Array:
	var h := _hints_base()
	if not _undo.is_empty():
		h.append([["Cmd", "Z"], "撤销"])
	return h


func _hints_base() -> Array:
	if picking:
		return [[["↑", "↓"], "选择技能"], [["X"], "放入快捷栏"], [["C"], "取消"]]
	match row:
		ROW_TABS:
			return [[["←", "→"], "切换职业"], [["↑", "↓"], "选择"], [["C"], "返回"]]
		ROW_LIST:
			return [[["↑", "↓"], "浏览技能"], [["←", "→"], "目标格"], [["X"], "放入"], [["C"], "回快捷栏"]]
		ROW_SLOTS:
			return [[["←", "→"], "选择格子"], [["X"], "更换技能"], [["Z"], "清空"], [["C"], "返回"]]
	return [[["←", "→"], "选择"], [["X"], "确认"], [["C"], "返回"]]


func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	UiKit.fade(self, 0.55)
	UiKit.title_text(self, Vector2(0, 24), "快捷栏设置 · %s（所有模式通用）" % String(Data.classes.get(view.cid, {}).get("name", "")), 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	view.draw(self, Vector2((800.0 - MovelistView.total_width()) / 2.0, VIEW_AT.y), time)
	_draw_bar()


func _draw_bar() -> void:
	var c := UiKit.window(self, BAR)
	UiKit.title_text(self, c.position + Vector2(0, 2), "快捷栏", 12)
	UiKit.text(self, Vector2(c.end.x - 148.0, c.position.y + 52), "双人模式只启用 1~6 格", "hint", 12)
	UiKit.text(self, Vector2(c.position.x, c.position.y + 52), "按职业分别保存", "hint", 12)
	_draw_saved(Vector2(c.position.x, c.position.y + 18))
	var list := view.skills()
	var by_key := {}
	for s in list:
		by_key[String(s.get("key", ""))] = s
	var prof: Dictionary = Settings.binds.get("solo", {})
	for i in 12:
		var r := _slot_rect(i, c)
		var focused := (row == ROW_SLOTS and i == slot_i and not dragging) or (dragging and _slot_at(_mouse) == i)
		if focused:   # 选中高亮是不透明底：先画、外扩露出金边（DESIGN §3.3）
			UiKit.highlight(self, r.grow(6), time)
		UiKit.put(self, UiKit.WC, 147, r.position)
		var key: String = slots[i]
		if by_key.has(key):
			UiArt.skill_icon(self, by_key[key], r.position + Vector2(3, 3), 30)
		var codes: Array = prof.get("s%d" % (i + 1), [])
		if not codes.is_empty():
			if not UiKit.key_badge(self, r.position + Vector2(3, 3), int(codes[0]), 30):
				UiKit.text(self, r.position + Vector2(3, 2), OS.get_keycode_string(int(codes[0])), "accent", 12)
		if (picking or row == ROW_LIST) and i == slot_i:   # 挑技能 / 浏览列表时标出目标格
			UiKit.text(self, r.position + Vector2(0, SLOT + 4), "▲", "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, SLOT)
	for b in BUTTONS.size():
		var st := "focus" if row == ROW_BTNS and b == btn_i else "normal"
		UiKit.button(self, _button_rect(b), BUTTONS[b], st, "secondary", time)
	if dragging and by_key.has(drag_key):   # 拖拽中的图标跟随鼠标（半透明）
		UiArt.skill_icon(self, by_key[drag_key], _mouse - Vector2(15, 15), 30, false, Color(1, 1, 1, 0.6))
		if drag_from >= 0 and _slot_at(_mouse) < 0:   # 从格子拖出：提示松手后会怎样
			var clear := not BAR.grow(CLEAR_MARGIN).has_point(_mouse)
			UiKit.text(self, _mouse + Vector2(18, -4), "松开 = 清空此格" if clear else "松开取消", "warn" if clear else "hint", 12)


## “已保存”短提示：保存后约 SAVED_SHOW 秒，0.12 秒淡入、最后 0.3 秒淡出（强调色点阵字 + 黑描边）。
func _draw_saved(pos: Vector2) -> void:
	var e := time - _saved_at
	if e < 0.0 or e > SAVED_SHOW:
		return
	var a := clampf(minf(e / 0.12, (SAVED_SHOW - e) / 0.3), 0.0, 1.0)
	var f := UiKit.font_for(12)
	var base := pos + Vector2(0, f.get_ascent(12))
	draw_string_outline(f, base, _saved_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.9 * a))
	draw_string(f, base, _saved_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiKit.STYLE["accent"], a))


## 自检用：最近一次保存后经过的秒数。
func saved_elapsed() -> float:
	return time - _saved_at


func _slot_rect(i: int, c: Rect2) -> Rect2:
	var x := c.position.x + 50.0 + i * SLOT_DX + (GROUP_GAP if i >= 6 else 0.0)
	return Rect2(Vector2(x, c.position.y + 14), Vector2(SLOT, SLOT))
