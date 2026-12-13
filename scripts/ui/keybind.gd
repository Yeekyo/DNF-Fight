extends "res://scripts/ui/screen_base.gd"
## 键位设置（DESIGN.md §6.6）：原版“键盘设置”式外观——上半原版虚拟键盘（interface2/keyoption），
## 当前方案已绑定的键按用途上色、选中动作的键套蓝色选中框；下半 3 列动作列表（7 行 × 3）用来选择和改键。
## 分页签切换三套方案（← →）；确认后进入“请按键…”，按任意键（或用鼠标点虚拟键盘上的键）写入该动作的第一个键位。
## 同一方案里被多个动作占用的键标红“冲突”。鼠标：点键查看绑定的动作、点列表行选择 / 再点改键、点分页签 / 按钮。

const WIN := Rect2(20, 14, 760, 548)
const KO := "interface2/keyoption/keyoption"
const U := 27.0                 # 一个键位的步长（26 键帽 + 1 间隙）
const KB_W := 611.0             # 键盘总宽（主键区 404 + 10 + 方向区 80 + 10 + 小键盘 107）
const KB_H := 166.0
const ROWS := 7                 # 动作列表 7 行 × 3 列
const ROW_H := 28.0

## 键帽底色组（原版 keyoption：每组 7 种形状 = 26 / 44 / 35 / 53 / 62 / 142 宽，26×53 竖键）。
## 用途 → 颜色是估的（原版素材没有说明）：黄 = 移动 / 攻击 / 跳跃 / 技能键，绿 = 快捷栏，紫 = Space 键，红 = 系统，米白 = 未绑定。
const CAP_BASE := {"none": 0, "basic": 7, "slot": 14, "system": 21, "awk": 126}
const SWATCH := {"basic": 120, "slot": 122, "awk": 137, "system": 121}
const GROUP_NAMES := {"basic": "移动 / 攻击", "slot": "快捷栏", "awk": "Space 键", "system": "系统"}
const SHAPE_W := [26.0, 44.0, 35.0, 53.0, 62.0, 142.0]
const SEL_FRAME := 28           # 蓝色选中框 28~34（同形状，四周各大 6px）

var prof_idx := 0
var waiting := false
var hover_code := -1            # 鼠标悬停的虚拟键
var _keys: Array = []           # [{code, rect, glyph, label}]（相对键盘原点）
var _blink := 0.0


func _ready() -> void:
	super._ready()
	title = "键位设置"
	for a in Settings.ACTIONS:
		items.append({"act": func(): _start_wait()})
	items.append({"act": func(): _reset()})
	items.append({"act": func(): on_back()})
	_keys = layout()
	_update_hints()


func _update_hints() -> void:
	if waiting:
		hints = [[["任意键"], "设为该键位（也可点虚拟键盘）"]]
	else:
		hints = [[["↑", "↓"], "选择"], [["←", "→"], "切换方案"], [["X"], "修改"], [["C"], "返回"]]


func _process(d: float) -> void:
	_blink += d
	if waiting:
		time += d
		queue_redraw()
		return
	super._process(d)


func on_lr() -> void:
	if Inputs.menu("left"):
		prof_idx = (prof_idx - 1 + 3) % 3; Sfx.play("ui_move")
	if Inputs.menu("right"):
		prof_idx = (prof_idx + 1) % 3; Sfx.play("ui_move")


func _start_wait() -> void:
	waiting = true
	_update_hints()


func _reset() -> void:
	var p: String = Settings.PROFILES[prof_idx]
	Settings.binds[p] = Settings.defaults()[p]


func on_back() -> void:
	Settings.save_settings()
	Game.goto("settings")


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse(event)
		return
	if not waiting or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	_assign(event.physical_keycode)
	get_viewport().set_input_as_handled()


## 把键码写成当前动作的第一个键位。
func _assign(code: int) -> void:
	var prof: String = Settings.PROFILES[prof_idx]
	var act: String = Settings.ACTIONS[sel]
	var list: Array = Settings.binds[prof].get(act, []).duplicate()
	if list.is_empty():
		list = [code]
	else:
		list[0] = code
	Settings.binds[prof][act] = list
	waiting = false
	_update_hints()
	Inputs.flush_menu()   # 刚按下的键不再当成菜单的确认 / 返回
	Sfx.play("ui_ok")


# ------------------------------------------------------------------ 鼠标
func _mouse(event: InputEventMouse) -> void:
	var p: Vector2 = event.position
	var c := _content()
	hover_code = _key_at(p - _kb_origin(c))
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	get_viewport().set_input_as_handled()
	if waiting:
		if hover_code >= 0:   # 改键中点虚拟键 = 按下该键
			_assign(hover_code)
		return
	if pressing >= 0:
		return
	if hover_code >= 0:   # 点键：选中绑定了它的动作
		var a := _action_of(hover_code)
		if a >= 0:
			sel = a
			Sfx.play("ui_move")
		return
	for i in 3:
		if _tab_rect(c, i).has_point(p) and i != prof_idx:
			prof_idx = i
			Sfx.play("ui_move")
			return
	for i in Settings.ACTIONS.size():
		if _row_rect(c, i).has_point(p):
			if i == sel:
				activate(i)   # 再点一次 = 改键
			else:
				sel = i
				Sfx.play("ui_move")
			return
	var n := Settings.ACTIONS.size()
	for b in 2:
		if _button_rect(c, b).has_point(p):
			sel = n + b
			activate(n + b)
			return


## 当前方案里绑定了该键的第一个动作；没有返回 -1。
func _action_of(code: int) -> int:
	var prof: String = Settings.PROFILES[prof_idx]
	for i in Settings.ACTIONS.size():
		if code in Settings.binds[prof].get(Settings.ACTIONS[i], []):
			return i
	return -1


func _key_at(local: Vector2) -> int:
	for k in _keys:
		if (k["rect"] as Rect2).has_point(local):
			return int(k["code"])
	return -1


# ------------------------------------------------------------------ 布局
func _content() -> Rect2:
	return Rect2(WIN.position + Vector2(16, 42), WIN.size - Vector2(32, 58))


func _kb_panel(c: Rect2) -> Rect2:
	return Rect2(c.position.x, c.position.y + 22, c.size.x, 200)


func _kb_origin(c: Rect2) -> Vector2:
	var kp := _kb_panel(c)
	return Vector2(roundf(kp.position.x + (kp.size.x - KB_W) / 2.0), kp.position.y + 10)


func _list_panel(c: Rect2) -> Rect2:
	var kp := _kb_panel(c)
	return Rect2(c.position.x, kp.end.y + 6, c.size.x, ROWS * ROW_H + 10)


func _tab_rect(c: Rect2, i: int) -> Rect2:
	return Rect2(c.position.x + i * 92, c.position.y, 88, 21)


func _row_rect(c: Rect2, i: int) -> Rect2:
	var lp := _list_panel(c)
	var cw := (lp.size.x - 12.0) / 3.0
	return Rect2(lp.position.x + 6 + (i / ROWS) * cw, lp.position.y + 5 + (i % ROWS) * ROW_H, cw - 4, ROW_H - 2)


func _button_rect(c: Rect2, b: int) -> Rect2:
	var y := _list_panel(c).end.y + 8
	return Rect2(c.position.x + 20, y, 150, 20) if b == 0 else Rect2(c.end.x - 170, y, 150, 20)


## 原版虚拟键盘布局（坐标相对键盘原点，键帽 26 高、竖键 53 高）：主键区 / 编辑方向区 / 小键盘。
## glyph = keyoption 字形帧（35~119），-1 时用 label 代码写字（原版无 ' 和 NumLock 字形）。
static func layout() -> Array:
	var out: Array = []
	var r := [0.0, 32.0, 59.0, 86.0, 113.0, 140.0]
	# 第 0 行：Esc、F1~F12（4 个一组，组间 13）
	out.append(_key(KEY_ESCAPE, 0, r[0], 26, 35))
	for i in 12:
		out.append(_key(KEY_F1 + i, 54 + i * U + floorf(i / 4.0) * 13.0, r[0], 26, 36 + i))
	# 第 1 行：` 1~0 - = Backspace
	var row1 := [KEY_QUOTELEFT, KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]
	var g1 := [51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
	for i in row1.size():
		out.append(_key(row1[i], i * U, r[1], 26, g1[i]))
	out.append(_key(KEY_BACKSPACE, 351, r[1], 53, 64))
	# 第 2 行：Tab Q~] \
	out.append(_key(KEY_TAB, 0, r[2], 44, 70))
	var row2 := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I, KEY_O, KEY_P, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]
	for i in row2.size():
		out.append(_key(row2[i], 45 + i * U, r[2], 26, 71 + i))
	out.append(_key(KEY_BACKSLASH, 369, r[2], 35, 83))
	# 第 3 行：Caps A~' Enter
	out.append(_key(KEY_CAPSLOCK, 0, r[3], 53, 88))
	var row3 := [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON]
	for i in row3.size():
		out.append(_key(row3[i], 54 + i * U, r[3], 26, 89 + i))
	out.append(_key(KEY_APOSTROPHE, 54 + 10 * U, r[3], 26, -1, "'"))
	out.append(_key(KEY_ENTER, 351, r[3], 53, 99))
	# 第 4 行：Shift Z~/ Shift
	out.append(_key(KEY_SHIFT, 0, r[4], 62, 100))
	var row4 := [KEY_Z, KEY_X, KEY_C, KEY_V, KEY_B, KEY_N, KEY_M, KEY_COMMA, KEY_PERIOD, KEY_SLASH]
	var g4 := [101, 102, 103, 104, 105, 106, 107, 108, 109, 110]
	for i in row4.size():
		out.append(_key(row4[i], 63 + i * U, r[4], 26, g4[i]))
	out.append(_key(-2, 333, r[4], 71, 111))   # 右 Shift（物理键码与左 Shift 相同，只作显示）
	# 第 5 行：Ctrl Alt Space Alt Ctrl
	out.append(_key(KEY_CTRL, 0, r[5], 44, 112))
	out.append(_key(KEY_ALT, 45, r[5], 35, 113))
	out.append(_key(KEY_SPACE, 81, r[5], 242, 114))
	out.append(_key(-3, 324, r[5], 35, 113))
	out.append(_key(-4, 360, r[5], 44, 112))
	# 编辑 / 方向区
	var nx := 414.0
	var nav := [[KEY_PRINT, 48, 0, 0], [KEY_SCROLLLOCK, 49, 1, 0], [KEY_PAUSE, 50, 2, 0],
		[KEY_INSERT, 65, 0, 1], [KEY_HOME, 66, 1, 1], [KEY_PAGEUP, 67, 2, 1],
		[KEY_DELETE, 84, 0, 2], [KEY_END, 85, 1, 2], [KEY_PAGEDOWN, 86, 2, 2],
		[KEY_UP, 115, 1, 4], [KEY_LEFT, 116, 0, 5], [KEY_DOWN, 117, 1, 5], [KEY_RIGHT, 118, 2, 5]]
	for e in nav:
		out.append(_key(e[0], nx + e[2] * U, r[e[3]], 26, e[1]))
	# 小键盘
	var px := 504.0
	out.append(_key(KEY_NUMLOCK, px, r[1], 26, -1, "Lk"))
	out.append(_key(KEY_KP_DIVIDE, px + U, r[1], 26, 68))
	out.append(_key(KEY_KP_MULTIPLY, px + 2 * U, r[1], 26, 69))
	out.append(_key(KEY_KP_SUBTRACT, px + 3 * U, r[1], 26, 62))
	var pad := [[KEY_KP_7, 58, 0, 2], [KEY_KP_8, 59, 1, 2], [KEY_KP_9, 60, 2, 2],
		[KEY_KP_4, 55, 0, 3], [KEY_KP_5, 56, 1, 3], [KEY_KP_6, 57, 2, 3],
		[KEY_KP_1, 52, 0, 4], [KEY_KP_2, 53, 1, 4], [KEY_KP_3, 54, 2, 4]]
	for e in pad:
		out.append(_key(e[0], px + e[2] * U, r[e[3]], 26, e[1]))
	out.append(_key(KEY_KP_ADD, px + 3 * U, r[2], 26, 87, "", 53))
	out.append(_key(KEY_KP_ENTER, px + 3 * U, r[4], 26, -1, "Ent", 53))
	out.append(_key(KEY_KP_0, px, r[5], 53, 119))
	out.append(_key(KEY_KP_PERIOD, px + 2 * U, r[5], 26, 109))
	return out


static func _key(code: int, x: float, y: float, w: float, glyph: int, label := "", h := 26.0) -> Dictionary:
	return {"code": code, "rect": Rect2(x, y, w, h), "glyph": glyph, "label": label}


## 动作 → 颜色组。
static func group_of(act: String) -> String:
	if act.begins_with("s") and act.substr(1).is_valid_int():
		return "slot"
	if act == "awk":
		return "awk"
	if act == "start":
		return "system"
	return "basic"


## 本方案里每个键码被几个动作占用。
func _usage(prof: String) -> Dictionary:
	var u := {}
	for a in Settings.ACTIONS:
		for k in Settings.binds[prof].get(a, []):
			u[int(k)] = int(u.get(int(k), 0)) + 1
	return u


# ------------------------------------------------------------------ 绘制
func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	var c := UiKit.window(self, WIN, title)
	for i in Settings.PROFILES.size():
		var pname: String = Settings.PROFILE_NAMES[Settings.PROFILES[i]].replace("（左侧）", "").replace("（右侧）", "")
		UiKit.tab(self, _tab_rect(c, i), pname, "selected" if i == prof_idx else "normal")
	var prof: String = Settings.PROFILES[prof_idx]
	_draw_keyboard(c, prof)
	_draw_list(c, prof)
	var n := Settings.ACTIONS.size()
	UiKit.button(self, _button_rect(c, 0), "恢复默认", state_of(n), "secondary", time)
	UiKit.button(self, _button_rect(c, 1), "返回", state_of(n + 1), "secondary", time)
	var gy := _button_rect(c, 0).end.y + 6
	UiKit.text(self, Vector2(c.position.x, gy), "手柄（固定）：X 攻击 / A 跳跃 / B 技能键 / L3 Space / Y LB RB LT RT R3 = 快捷栏 1~6", "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)


func _draw_keyboard(c: Rect2, prof: String) -> void:
	var kp := _kb_panel(c)
	UiKit.panel(self, kp)
	var o := _kb_origin(c)
	# 键码 → 颜色组（同一键被多个动作占用时取第一个动作的组）
	var groups := {}
	for a in Settings.ACTIONS:
		for k in Settings.binds[prof].get(a, []):
			if not groups.has(int(k)):
				groups[int(k)] = group_of(a)
	var cur_keys: Array = Settings.binds[prof].get(Settings.ACTIONS[sel], []) if sel < Settings.ACTIONS.size() else []
	var show_sel := not waiting or fmod(_blink, 0.5) < 0.3   # 改键中选中框闪烁
	for k in _keys:
		var code := int(k["code"])
		var r: Rect2 = (k["rect"] as Rect2)
		r.position += o
		var base: int = CAP_BASE[groups.get(code, "none")]
		_cap(base, r)
		var g := int(k["glyph"])
		if g >= 0:
			var gs := UiKit.size_of(KO, g)
			UiKit.put(self, KO, g, (r.position + (r.size - gs) / 2.0).round())
		else:
			UiKit.text(self, r.position + Vector2(0, (r.size.y - 12.0) / 2.0 - 1.0), String(k["label"]), "key", 12, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if show_sel and code in cur_keys:
			_cap(SEL_FRAME, r.grow(6))
		elif code == hover_code and code >= 0:
			draw_rect(r, Color(1, 1, 1, 0.18))
	# 图例 + 悬停说明
	var ly := kp.end.y - 20
	var lx := kp.position.x + 14
	for gname in ["basic", "slot", "awk", "system"]:
		UiKit.put(self, KO, SWATCH[gname], Vector2(lx, ly + 2))
		lx += 14
		lx += UiKit.text(self, Vector2(lx, ly), GROUP_NAMES[gname], "body", 12) + 18
	var info := ""
	if waiting:
		info = "请按键，或点虚拟键盘上的键…"
	elif hover_code >= 0:
		var a := _action_of(hover_code)
		info = "%s：%s" % [UiKit.key_label(hover_code), Settings.ACTION_NAMES[Settings.ACTIONS[a]] if a >= 0 else "未绑定"]
	if info != "":
		UiKit.text(self, Vector2(kp.end.x - 314, ly), info, "accent", 12, HORIZONTAL_ALIGNMENT_RIGHT, 300)


## 键帽 / 选中框：标准宽度用原版对应形状帧，其它宽度三片拉伸（53 宽帧，选中框用 65 宽帧）。
func _cap(base: int, r: Rect2) -> void:
	var sel_frame := base == SEL_FRAME
	var pad := 12.0 if sel_frame else 0.0
	var w := r.size.x - pad
	if r.size.y - pad > 30.0:   # 竖键（小键盘 + / Enter）
		UiKit.put(self, KO, base + 6, r.position)
		return
	var shape := SHAPE_W.find(w)
	if shape >= 0:
		UiKit.put(self, KO, base + shape, r.position)
	else:
		UiKit.slice3(self, KO, base + 3, r, 8.0 + pad / 2.0, 8.0 + pad / 2.0)


func _draw_list(c: Rect2, prof: String) -> void:
	var lp := _list_panel(c)
	UiKit.panel(self, lp)
	var usage := _usage(prof)
	for i in Settings.ACTIONS.size():
		var a: String = Settings.ACTIONS[i]
		var rr := _row_rect(c, i)
		var focused := i == sel
		if focused:
			UiKit.highlight(self, rr, time)
		UiKit.put(self, KO, SWATCH[group_of(a)], Vector2(rr.position.x + 6, rr.position.y + 8))
		UiKit.text(self, Vector2(rr.position.x + 20, rr.position.y + 6), Settings.ACTION_NAMES[a], "accent" if focused else "body", 12)
		if focused and waiting:
			var box := Rect2(rr.end.x - 110, rr.position.y + 4, 104, 16)
			UiKit.three(self, UiKit.WC, 340, 341, 342, box)
			UiKit.text(self, Vector2(box.position.x, rr.position.y + 6), "请按键…", "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, box.size.x)
			continue
		var keys: Array = Settings.binds[prof].get(a, [])
		var labels: Array = []
		var conflict := false
		for k in keys.slice(0, 2):
			labels.append(UiKit.key_label(int(k)))
			if int(usage.get(int(k), 0)) > 1:
				conflict = true
		var x := rr.end.x - 4
		for j in range(labels.size() - 1, -1, -1):
			x -= UiKit.keycap_width(labels[j])
			UiKit.keycap(self, Vector2(x, rr.position.y + 1), labels[j])
			x -= 4
		if keys.is_empty():
			UiKit.text(self, Vector2(rr.end.x - 104, rr.position.y + 6), "未设置", "hint", 12, HORIZONTAL_ALIGNMENT_RIGHT, 100)
		elif conflict:
			UiKit.text(self, Vector2(x - 34, rr.position.y + 6), "冲突", "warn", 12, HORIZONTAL_ALIGNMENT_RIGHT, 30)
