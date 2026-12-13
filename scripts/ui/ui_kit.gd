class_name UiKit
## DESIGN.md §5 的界面组件（原版素材，60 版风格）。静态函数，画在传入的 CanvasItem 上。
## 帧号 / 切法见 DESIGN.md §3；坐标一律是“左上角”（文字也按字顶定位），与 tools/ui_preview.py 的效果图一致。
## 界面只调用这里的组件，不直接拼图集帧号。

const WC := "interface/windowcommon"
const BTN := "interface/commonbtn01"
const SKW := "interface/skillbuywindow"
const KEYCAP := "ui_gen/keycap"
const BADGE := "interface/keyshortcut"
const SLOT := "interface2/channel/channelselect/channelslot/channelslot"
const SERVER_BASE := "interface2/channel/serverselect/base/server_base"
const CHANNEL_BG := "interface2/channel/channelselect/channelbackground/channelbackground"
const CC_UI := "interface2/classchange/classchange_ui"
const CC_BT := "interface2/classchange/classchange_bt/classchange_bt"
const CC_TXT := "interface2/classchange/classchange_txt/classchange_txt"
const SEL_ANI := "interface/selectcharactereffectanimation"
const LOADING := "interface2/loading_dungeon/loading_dungeon"

# §2 颜色
const GOLD := Color("#ffd84a")
const GOLD_SHADOW := Color("#735a00")
const STYLE := {
	"body": Color("#ffffff"), "hint": Color("#b4b4b4"), "accent": Color("#f0b400"), "awaken": Color("#d7a8ff"),
	"warn": Color("#ff6a5a"), "btn": Color("#3c2a0a"), "btn2": Color("#282828"), "off": Color("#6e6450"),
	"blue": Color("#5fb4ff"), "red": Color("#ff6650"), "key": Color("#1e1c18"),
}
const NO_OUTLINE := ["btn", "btn2", "off", "key"]

const CAP_IDX := {"↑": 2, "←": 3, "↓": 4, "→": 5, "Z": 6, "X": 7, "C": 8}
const CAP_W := 24.0

static var _badge: Dictionary = {}
static var _add_mat: CanvasItemMaterial = null


# ================================================================== 基础绘制
static func put(ci: CanvasItem, img: String, idx: int, at: Vector2, scale := 1.0, col := Color.WHITE, use_offset := false) -> Vector2:
	var f := Res.frame(img, idx)
	if f.is_empty():
		return Vector2.ZERO
	var r: Rect2 = f["region"]
	var off: Vector2 = f["offset"] if use_offset else Vector2.ZERO
	ci.draw_texture_rect_region(f["tex"], Rect2(at + off * scale, r.size * scale), r, col)
	return r.size * scale


static func size_of(img: String, idx: int) -> Vector2:
	var f := Res.frame(img, idx)
	return (f["region"] as Rect2).size if not f.is_empty() else Vector2.ZERO


## 把帧拉伸到 rect。
static func stretch(ci: CanvasItem, img: String, idx: int, rect: Rect2, col := Color.WHITE) -> void:
	var f := Res.frame(img, idx)
	if f.is_empty() or rect.size.x <= 0 or rect.size.y <= 0:
		return
	ci.draw_texture_rect_region(f["tex"], rect, f["region"], col)


## 把帧平铺满 rect（末尾按剩余尺寸裁切）。
static func tile(ci: CanvasItem, img: String, idx: int, rect: Rect2, col := Color.WHITE) -> void:
	var f := Res.frame(img, idx)
	if f.is_empty() or rect.size.x <= 0 or rect.size.y <= 0:
		return
	var r: Rect2 = f["region"]
	var y := 0.0
	while y < rect.size.y:
		var h := minf(r.size.y, rect.size.y - y)
		var x := 0.0
		while x < rect.size.x:
			var w := minf(r.size.x, rect.size.x - x)
			ci.draw_texture_rect_region(f["tex"], Rect2(rect.position + Vector2(x, y), Vector2(w, h)), Rect2(r.position, Vector2(w, h)), col)
			x += r.size.x
		y += r.size.y


## 九宫格：ids = 9 个帧号（左上、上、右上、左、中、右、左下、下、右下），边和中间平铺。
static func nine(ci: CanvasItem, img: String, ids: Array, rect: Rect2, col := Color.WHITE) -> void:
	var s: Array = []
	for i in ids:
		s.append(size_of(img, i))
	var lw: float = maxf(s[0].x, maxf(s[3].x, s[6].x))
	var rw: float = maxf(s[2].x, maxf(s[5].x, s[8].x))
	var th: float = maxf(s[0].y, maxf(s[1].y, s[2].y))
	var bh: float = maxf(s[6].y, maxf(s[7].y, s[8].y))
	var p := rect.position
	var w := rect.size.x
	var h := rect.size.y
	tile(ci, img, ids[4], Rect2(p + Vector2(lw, th), Vector2(w - lw - rw, h - th - bh)), col)
	tile(ci, img, ids[1], Rect2(p + Vector2(lw, 0), Vector2(w - lw - rw, th)), col)
	tile(ci, img, ids[7], Rect2(p + Vector2(lw, h - bh), Vector2(w - lw - rw, bh)), col)
	tile(ci, img, ids[3], Rect2(p + Vector2(0, th), Vector2(lw, h - th - bh)), col)
	tile(ci, img, ids[5], Rect2(p + Vector2(w - rw, th), Vector2(rw, h - th - bh)), col)
	put(ci, img, ids[0], p, 1.0, col)
	put(ci, img, ids[2], p + Vector2(w - s[2].x, 0), 1.0, col)
	put(ci, img, ids[6], p + Vector2(0, h - s[6].y), 1.0, col)
	put(ci, img, ids[8], p + Vector2(w - s[8].x, h - s[8].y), 1.0, col)


## 三片（左、中平铺、右三个帧）；vstretch = 三片都纵向拉伸到 rect 高度（选中高亮）。
static func three(ci: CanvasItem, img: String, l: int, m: int, r: int, rect: Rect2, col := Color.WHITE, vstretch := false) -> void:
	var ls := size_of(img, l)
	var rs := size_of(img, r)
	var p := rect.position
	var w := rect.size.x
	if vstretch:
		var h := rect.size.y
		stretch(ci, img, l, Rect2(p, Vector2(ls.x, h)), col)
		stretch(ci, img, m, Rect2(p + Vector2(ls.x, 0), Vector2(w - ls.x - rs.x, h)), col)
		stretch(ci, img, r, Rect2(p + Vector2(w - rs.x, 0), Vector2(rs.x, h)), col)
	else:
		put(ci, img, l, p, 1.0, col)
		tile(ci, img, m, Rect2(p + Vector2(ls.x, 0), Vector2(w - ls.x - rs.x, ls.y)), col)
		put(ci, img, r, p + Vector2(w - rs.x, 0), 1.0, col)


## 单帧三片：帧左 left px + 中间平铺 + 右 right px（分页签、宽键帽）。
static func slice3(ci: CanvasItem, img: String, idx: int, rect: Rect2, left: float, right: float, col := Color.WHITE) -> void:
	var f := Res.frame(img, idx)
	if f.is_empty():
		return
	var r: Rect2 = f["region"]
	var tex: Texture2D = f["tex"]
	var h := r.size.y
	var p := rect.position
	ci.draw_texture_rect_region(tex, Rect2(p, Vector2(left, h)), Rect2(r.position, Vector2(left, h)), col)
	var mid := Rect2(r.position + Vector2(left, 0), Vector2(r.size.x - left - right, h))
	var x := left
	while x < rect.size.x - right:
		var w := minf(mid.size.x, rect.size.x - right - x)
		ci.draw_texture_rect_region(tex, Rect2(p + Vector2(x, 0), Vector2(w, h)), Rect2(mid.position, Vector2(w, h)), col)
		x += mid.size.x
	ci.draw_texture_rect_region(tex, Rect2(p + Vector2(rect.size.x - right, 0), Vector2(right, h)),
		Rect2(r.position + Vector2(r.size.x - right, 0), Vector2(right, h)), col)


## 加色（线性减淡）材质：黑底特效（选人星光等）挂在用它的子节点上画。
static func add_material() -> CanvasItemMaterial:
	if _add_mat == null:
		_add_mat = CanvasItemMaterial.new()
		_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_mat


# ================================================================== 文字（§2）
## 12 / 24 号用点阵字，其它字号用平滑字。
static func font_for(sz: int) -> Font:
	return Data.pixel_font() if sz == 12 or sz == 24 else Data.ui_font()


static func text_width(s: String, sz := 12) -> float:
	return font_for(sz).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x


## pos = 文字左上角；align 相对 width；返回文字宽度。
static func text(ci: CanvasItem, pos: Vector2, s: String, style := "body", sz := 12, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 2) -> float:
	var f := font_for(sz)
	var col: Color = STYLE.get(style, STYLE["body"])
	var base := pos + Vector2(0, f.get_ascent(sz))
	if outline > 0 and not style in NO_OUTLINE:
		ci.draw_string_outline(f, base, s, align, width, sz, outline * 2, Color(0, 0, 0, 0.9))
	ci.draw_string(f, base, s, align, width, sz, col)
	return text_width(s, sz)


## 金色标题字（阴影 + 黑描边）。
static func title_text(ci: CanvasItem, pos: Vector2, s: String, sz := 12, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> float:
	var f := font_for(sz)
	var base := pos + Vector2(0, f.get_ascent(sz))
	ci.draw_string_outline(f, base + Vector2(0, 2), s, align, width, sz, 4, Color.BLACK)
	ci.draw_string(f, base + Vector2(0, 2), s, align, width, sz, GOLD_SHADOW)
	ci.draw_string_outline(f, base, s, align, width, sz, 4, Color.BLACK)
	ci.draw_string(f, base, s, align, width, sz, GOLD)
	return text_width(s, sz)


## 自动换行的段落；返回占用高度。
static func paragraph(ci: CanvasItem, rect: Rect2, s: String, style := "body", sz := 12, line_h := 16.0) -> float:
	var f := font_for(sz)
	var y := 0.0
	for para in s.replace("\r\n", "\n").split("\n"):
		var line := ""
		for ch in para:
			if f.get_string_size(line + ch, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > rect.size.x and line != "":
				if y + line_h <= rect.size.y:
					text(ci, rect.position + Vector2(0, y), line, style, sz)
				y += line_h
				line = ""
			line += ch
		if y + line_h <= rect.size.y:
			text(ci, rect.position + Vector2(0, y), line, style, sz)
		y += line_h
	return y


# ================================================================== 组件（§5）
## 主窗口（windowcommon 0~8）+ 可选标题栏（9/10/11）；返回内容区。
static func window(ci: CanvasItem, rect: Rect2, title := "") -> Rect2:
	nine(ci, WC, [0, 1, 2, 3, 4, 5, 6, 7, 8], rect)
	if title == "":
		return rect.grow(-16)
	var bx := rect.position.x - 6
	var by := rect.position.y - 8
	var bw := rect.size.x + 12
	put(ci, WC, 9, Vector2(bx, by))
	tile(ci, WC, 10, Rect2(bx + 103, by, bw - 103 - 80, 44))
	put(ci, WC, 11, Vector2(bx + bw - 80, by))
	title_text(ci, Vector2(rect.position.x, by + 14), title, 12, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	return Rect2(rect.position + Vector2(16, 42), rect.size - Vector2(32, 58))


## 金线黑底面板。
static func panel(ci: CanvasItem, rect: Rect2) -> void:
	nine(ci, WC, [204, 205, 206, 207, 208, 209, 210, 211, 212], rect)


## 金线圆角小框。
static func info_box(ci: CanvasItem, rect: Rect2) -> void:
	nine(ci, WC, [387, 388, 389, 390, 391, 392, 393, 394, 395], rect)


## 按钮。state: normal / focus / pressed / disabled；kind: primary（羊皮纸）/ secondary（石质）。
static func button(ci: CanvasItem, rect: Rect2, label: String, state := "normal", kind := "primary", t := 0.0) -> void:
	var dy := 1.0 if state == "pressed" else 0.0
	if kind == "primary":
		var base: int = {"normal": 323, "focus": 326, "pressed": 329, "disabled": 323}[state]
		var col := Color(0.55, 0.55, 0.55) if state == "disabled" else Color.WHITE
		three(ci, WC, base, base + 1, base + 2, Rect2(rect.position, Vector2(rect.size.x, 23)), col)
		text(ci, rect.position + Vector2(0, 5 + dy), label, "off" if state == "disabled" else "btn", 12, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)
	else:
		if state == "focus":   # 石质按钮焦点帧不明显：垫一层外扩高亮（DESIGN §4）
			highlight(ci, Rect2(rect.position - Vector2(6, 6), Vector2(rect.size.x + 12, 32)), t)
		var base2: int = {"normal": 166, "focus": 163, "pressed": 160, "disabled": 169}[state]
		three(ci, WC, base2, base2 + 1, base2 + 2, Rect2(rect.position, Vector2(rect.size.x, 20)))
		text(ci, rect.position + Vector2(0, 4 + dy), label, "off" if state == "disabled" else "btn2", 12, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


## 选中高亮（windowcommon 194~196，中间是不透明金色：先画它再画内容）；t 秒用于呼吸闪烁。
static func highlight(ci: CanvasItem, rect: Rect2, t := 0.0) -> void:
	var a := 0.875 + 0.125 * sin(t * TAU / 1.2)
	three(ci, WC, 194, 195, 196, rect, Color(1, 1, 1, a), true)


## 主菜单项：channelslot 头像槽 + 文字；焦点时外扩高亮露出金边。
static func menu_slot(ci: CanvasItem, pos: Vector2, label: String, avatar: int, focused: bool, t := 0.0) -> void:
	if focused:
		highlight(ci, Rect2(pos - Vector2(7, 6), Vector2(200, 52)), t)
	put(ci, SLOT, avatar, pos)
	text(ci, pos + Vector2(74, 14), label, "accent" if focused else "body", 12)


## 数值行：标签 …… ◀ 值 ▶。
static func value_row(ci: CanvasItem, rect: Rect2, label: String, value: String, focused: bool, t := 0.0, value_w := 150.0) -> void:
	if focused:
		highlight(ci, Rect2(rect.position - Vector2(4, 0), rect.size + Vector2(8, 0)), t)
	var ty := rect.position.y + (rect.size.y - 12) / 2.0
	text(ci, Vector2(rect.position.x + 12, ty), label, "body", 12)
	var vx := rect.end.x - value_w - 12
	var cy := rect.position.y + rect.size.y / 2.0
	put(ci, BTN, 57 if focused else 56, Vector2(vx, cy - 5))
	put(ci, BTN, 60 if focused else 59, Vector2(vx + value_w - 12, cy - 5))
	text(ci, Vector2(vx + 12, ty), value, "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, value_w - 24)


## 开关行：标签 …… □/☑。
static func check_row(ci: CanvasItem, rect: Rect2, label: String, on: bool, focused: bool, t := 0.0) -> void:
	if focused:
		highlight(ci, Rect2(rect.position - Vector2(4, 0), rect.size + Vector2(8, 0)), t)
	text(ci, Vector2(rect.position.x + 12, rect.position.y + (rect.size.y - 12) / 2.0), label, "body", 12)
	checkbox(ci, Vector2(rect.end.x - 28, rect.position.y + (rect.size.y - 16) / 2.0), on, focused)


static func checkbox(ci: CanvasItem, pos: Vector2, on: bool, focused: bool) -> void:
	put(ci, WC, (51 if focused else 50) if on else 49, pos)


## 分页签：state normal / focus / selected / disabled。
static func tab(ci: CanvasItem, rect: Rect2, label: String, state := "normal") -> void:
	var i: int = {"normal": 110, "focus": 111, "selected": 112, "disabled": 113}[state]
	slice3(ci, WC, i, rect, 8, 8)
	var style := "body" if state == "selected" else ("off" if state == "disabled" else "btn2")
	text(ci, rect.position + Vector2(0, 4), label, style, 12, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


## 键帽：↑←↓→ / Z X C 用原版图，其它键 = 空白键帽 + 代码写键名（宽键三片加宽）；返回宽度。
static func keycap(ci: CanvasItem, pos: Vector2, key: String) -> float:
	if CAP_IDX.has(key):
		put(ci, KEYCAP, CAP_IDX[key], pos)
		return CAP_W
	var w := maxf(CAP_W, ceilf(text_width(key, 12)) + 12.0)
	if w <= CAP_W:
		put(ci, KEYCAP, 0, pos)
	else:
		slice3(ci, KEYCAP, 1, Rect2(pos, Vector2(w, CAP_W)), 6, 6)
	text(ci, pos + Vector2(0, 5), key, "key", 12, HORIZONTAL_ALIGNMENT_CENTER, w)
	return w


static func keycap_width(key: String) -> float:
	return CAP_W if CAP_IDX.has(key) else maxf(CAP_W, ceilf(text_width(key, 12)) + 12.0)


## skl 指令文本 → [键帽] 序列，连接词（+、按住状态下…）用强调色字；返回总宽。
static func command(ci: CanvasItem, pos: Vector2, cmd: String) -> float:
	var x := pos.x
	for tk in command_tokens(cmd):
		if tk["cap"]:
			x += keycap(ci, Vector2(x, pos.y), tk["s"]) + 2.0
		else:
			x += text(ci, Vector2(x + 1, pos.y + 5), tk["s"], "accent", 12) + 4.0
	return x - pos.x


## 去掉“操作指令 :”前缀的纯文本指令（列表行内用）。
static func command_plain(cmd: String) -> String:
	var s := cmd.replace("\r\n", " ").strip_edges()
	for pre in ["操作指令 :", "操作指令:", "操作指令：", "操作指令 ："]:
		s = s.trim_prefix(pre)
	return s.strip_edges()


static func command_tokens(cmd: String) -> Array:
	var s := command_plain(cmd)
	var out: Array = []
	var re := RegEx.create_from_string("Space|[↑↓←→]|(?<![A-Za-z])[A-Z](?![A-Za-z])")
	var last := 0
	for m in re.search_all(s):
		var gap := s.substr(last, m.get_start() - last).strip_edges()
		if gap != "":
			out.append({"s": gap, "cap": false})
		out.append({"s": m.get_string(), "cap": true})
		last = m.get_end()
	var tail := s.substr(last).strip_edges()
	if tail != "":
		out.append({"s": tail, "cap": false})
	return out


## 快捷栏红底键名角标（interface/keyshortcut），画在图标右下角；icon = 图标边长。
static func key_badge(ci: CanvasItem, icon_pos: Vector2, keycode: int, icon := 28.0) -> bool:
	if _badge.is_empty():
		for i in 26:
			_badge[KEY_A + i] = 55 + i
		for i in 10:
			_badge[KEY_0 + i] = 45 + i
		for i in 11:
			_badge[KEY_F1 + i] = 81 + i
		_badge.merge({KEY_LEFT: 0, KEY_RIGHT: 1, KEY_UP: 2, KEY_DOWN: 3, KEY_SPACE: 13, KEY_TAB: 31, KEY_ESCAPE: 26,
			KEY_SHIFT: 7, KEY_CTRL: 4, KEY_ALT: 10, KEY_SEMICOLON: 27, KEY_APOSTROPHE: 28, KEY_COMMA: 29, KEY_SLASH: 30,
			KEY_BRACKETLEFT: 104, KEY_BRACKETRIGHT: 105, KEY_BACKSPACE: 15, KEY_DELETE: 18, KEY_EQUAL: 14, KEY_MINUS: 24})
	if not _badge.has(keycode):
		return false
	put(ci, BADGE, _badge[keycode], icon_pos + Vector2(icon - 28.0, icon - 28.0), 1.0, Color.WHITE, true)
	return true


## 底部操作提示条：items = [[["↑", "↓"], "选择"], [["X"], "确认"], ...]；y 为键帽顶。
static func hint_bar(ci: CanvasItem, items: Array, y := 571.0, cx := 400.0) -> void:
	var total := 0.0
	for it in items:
		for k in it[0]:
			total += keycap_width(k) + 2.0
		total += 4.0 + text_width(it[1], 12) + 18.0
	var x := cx - (total - 18.0) / 2.0
	for it in items:
		for k in it[0]:
			x += keycap(ci, Vector2(x, y), k) + 2.0
		x += 4.0
		x += text(ci, Vector2(x, y + 6), it[1], "hint", 12) + 18.0


## 全屏黑场 / 压暗。
static func fade(ci: CanvasItem, a: float) -> void:
	if a > 0.0:
		ci.draw_rect(Rect2(0, 0, 800, 600), Color(0, 0, 0, a))


# ================================================================== 背景（§3.5）
## 大厅背景：左侧卡恩立绘 + 黑底 + 左上“Select your Destiny”。
static func lobby_bg(ci: CanvasItem, with_title := true) -> void:
	ci.draw_rect(Rect2(0, 0, 800, 600), Color.BLACK)
	put(ci, CHANNEL_BG, 6, Vector2.ZERO, 1.0, Color.WHITE, true)
	if with_title:
		put(ci, SERVER_BASE, 1, Vector2(6, -6))
		put(ci, SERVER_BASE, 0, Vector2(11, 2))


## 对战前流程背景（选人 / 选图 / VS）：转职界面底图 + 顶部渐变。
static func prep_bg(ci: CanvasItem) -> void:
	ci.draw_rect(Rect2(0, 0, 800, 600), Color.BLACK)
	put(ci, CC_UI, 0, Vector2.ZERO)
	put(ci, CC_UI, 2, Vector2.ZERO)


## 物理键码 → 键帽上的短名（方向键用 ↑↓←→ 以便画原版键帽）。
static func key_label(code: int) -> String:
	match code:
		KEY_LEFT: return "←"
		KEY_RIGHT: return "→"
		KEY_UP: return "↑"
		KEY_DOWN: return "↓"
		KEY_ESCAPE: return "Esc"
		KEY_BACKSPACE: return "Back"
		KEY_SEMICOLON: return ";"
		KEY_APOSTROPHE: return "'"
		KEY_SLASH: return "/"
		KEY_BACKSLASH: return "\\"
		KEY_COMMA: return ","
		KEY_PERIOD: return "."
		KEY_BRACKETLEFT: return "["
		KEY_BRACKETRIGHT: return "]"
		KEY_KP_ENTER: return "NumEnt"
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return "Num%d" % (code - KEY_KP_0)
	return OS.get_keycode_string(code)
