class_name MovelistView
extends RefCounted
## 出招表视图（DESIGN.md §6.5），主菜单出招表和对战暂停里的出招表共用。
## 左：原版技能列表窗 skillbuywindow 0（291×380，1 倍）：5 个基础职业分页签、7 行一页、焦点行 skillbuywindow 1（列表内例外的蓝框）、
##     原版滚动条、底部按钮孔放“返回”次按钮；每行 = 图标（快捷栏键名角标）+ 技能名（觉醒紫）+ 指令（强调色字）。
## 右：主窗口 432×380，标题 = 技能名：2 倍图标、指令键帽、冷却 / MP / 学习等级、技能说明。
## 数据：Data.classes[cid]["actives"]（公平决斗场冷却 / MP）。

const LIST_SIZE := Vector2(291, 380)
const DETAIL_SIZE := Vector2(432, 380)
const GAP := 17.0
const ROWS := 7
const ROW_DY := 39.0
## 5 个基础职业签铺满原版标签区（x18~272，签间 1px）：当前签显示转职名、按文字加宽，其余签平分剩余宽度并用两字简称（Data.JOBS short）
const TAB_AREA := 254.0
const TAB_GAP := 1.0

var cid := ""
var sel := 0
var scroll := 0
var show_cursor := true    # 列表焦点框（快捷栏设置里只在“挑技能”时显示）
var tab_focus := false     # 职业分页签是否处于焦点（当前职业的签用焦点帧）
var show_back := true      # 列表窗底部的“返回”按钮
## 底部按钮的文字 / 状态（快捷栏设置里改为“撤销”）。原版技能窗底图在这里有按钮凹槽，不画按钮会露出一个黑框。
var back_label := "返回"
var back_state := "normal"


func _init(class_id := "") -> void:
	cid = class_id if class_id != "" else Data.class_order[0]


func skills() -> Array:
	return Data.classes.get(cid, {}).get("actives", [])


## 让列表滚动到 sel 可见。
func ensure_visible() -> void:
	scroll = clampi(scroll, maxi(0, sel - ROWS + 1), sel)


## 处理菜单输入：↑↓ 选技能，←→ 切职业；确认 / 返回 返回 "close"，否则 ""。
func handle_input() -> String:
	var n := skills().size()
	if Inputs.menu("up") and n > 0:
		sel = (sel - 1 + n) % n; Sfx.play("ui_move")
	if Inputs.menu("down") and n > 0:
		sel = (sel + 1) % n; Sfx.play("ui_move")
	if Inputs.menu("left") or Inputs.menu("right"):
		var o: Array = Data.class_order
		cid = o[(o.find(cid) + (1 if Inputs.menu("right") else o.size() - 1)) % o.size()]
		sel = 0
		scroll = 0
		Sfx.play("ui_move")
	if Inputs.menu("ok") or Inputs.menu("back"):
		Sfx.play("ui_back")
		return "close"
	scroll = clampi(scroll, maxi(0, sel - ROWS + 1), sel)
	return ""


## 鼠标命中（只读）：at = 列表窗左上角（与 draw 相同）。第 k 个可见行的焦点框区域。
static func row_rect(at: Vector2, k: int) -> Rect2:
	return Rect2(at + Vector2(24, 45 + ROW_DY * k), Vector2(228, 38))


## 鼠标所在的技能序号（列表可见行内），没有返回 -1。
func skill_at(at: Vector2, p: Vector2) -> int:
	var n := skills().size()
	for k in ROWS:
		if scroll + k < n and row_rect(at, k).has_point(p):
			return scroll + k
	return -1


## 滚轮滚动列表（不改 sel）。
func scroll_by(d: int) -> void:
	scroll = clampi(scroll + d, 0, maxi(0, skills().size() - ROWS))


## 整体宽度 = 列表窗 + 间距 + 详情窗。
static func total_width() -> float:
	return LIST_SIZE.x + GAP + DETAIL_SIZE.x


## 画在 ci 上；at = 列表窗左上角；time 秒（高亮呼吸）。
func draw(ci: CanvasItem, at: Vector2, time := 0.0) -> void:
	_draw_list(ci, at, time)
	_draw_detail(ci, Rect2(at + Vector2(LIST_SIZE.x + GAP, 0), DETAIL_SIZE))


func _draw_list(ci: CanvasItem, at: Vector2, time: float) -> void:
	UiKit.put(ci, UiKit.SKW, 0, at)
	# 分页签：5 个基础职业（代替原版韩文标签）；当前职业所在的签显示转职名，←→ 按 Data.class_order 依次切换
	var ji := Data.job_index_of(cid)
	var n := Data.JOBS.size()
	var cur_label: String = Data.classes[cid]["name"]
	var cur_w := maxf(40.0, ceilf(UiKit.text_width(cur_label, 12)) + 10.0)
	var other_w := floorf((TAB_AREA - cur_w - TAB_GAP * (n - 1)) / (n - 1))
	var x := 18.0
	for i in n:
		var w := cur_w if i == ji else other_w
		var label: String = cur_label if i == ji else String(Data.JOBS[i].get("short", Data.JOBS[i]["name"]))
		var st := ("focus" if tab_focus else "selected") if i == ji else "normal"
		UiKit.tab(ci, Rect2(at + Vector2(x, 18), Vector2(w, 21)), label, st)
		x += w + TAB_GAP
	var list := skills()
	var slots := _slot_keys()
	for k in ROWS:
		var i := scroll + k
		if i >= list.size():
			break
		var s: Dictionary = list[i]
		var ry := at.y + 49 + ROW_DY * k
		if i == sel and show_cursor:   # 原版焦点框内部是不透明黑：先画再画内容
			UiKit.put(ci, UiKit.SKW, 1, Vector2(at.x + 24, at.y + 45 + ROW_DY * k))
		var ip := Vector2(at.x + 28, ry + 1)
		UiArt.skill_icon(ci, s, ip, 28)
		if slots.has(s.get("key", "")) and s.get("key", "") != "":
			UiKit.key_badge(ci, ip, slots[s["key"]], 28)
		UiKit.text(ci, Vector2(at.x + 66, ry), String(s.get("name", "")).replace(" ", ""), "awaken" if s.get("awakening", false) else "body", 12)
		var cmd := UiKit.command_plain(String(s.get("command_explain", "")))
		UiKit.text(ci, Vector2(at.x + 120, ry + 17), _fit(cmd if cmd != "" else "快捷栏", 132.0), "accent", 12, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 1)
	# 原版滚动条：轨道 2、滑块 3、上下箭头 4/5、6/7（可滚动方向用亮帧）
	UiKit.put(ci, UiKit.SKW, 2, at + Vector2(255, 66))
	UiKit.put(ci, UiKit.SKW, 5 if scroll > 0 else 4, at + Vector2(255, 51))
	UiKit.put(ci, UiKit.SKW, 7 if scroll + ROWS < list.size() else 6, at + Vector2(255, 299))
	var span := maxi(1, list.size() - ROWS)
	var sy := 66.0 + (233.0 - 16.0) * (float(scroll) / float(span) if list.size() > ROWS else 0.0)
	UiKit.put(ci, UiKit.SKW, 3, at + Vector2(255, sy))
	if show_back:
		UiKit.button(ci, back_rect(at), back_label, back_state, "secondary")


## 列表窗底部按钮的位置（at = 视图左上角）。
static func back_rect(at: Vector2) -> Rect2:
	return Rect2(at + Vector2(112, 332), Vector2(65, 20))


func _draw_detail(ci: CanvasItem, rect: Rect2) -> void:
	var list := skills()
	if list.is_empty():
		UiKit.window(ci, rect, "出招表")
		return
	var s: Dictionary = list[clampi(sel, 0, list.size() - 1)]
	var c := UiKit.window(ci, rect, String(s.get("name", "")).replace(" ", ""))
	UiArt.skill_icon(ci, s, c.position + Vector2(4, 4), 56)
	UiKit.text(ci, c.position + Vector2(74, 4), "觉醒技 · 指令" if s.get("awakening", false) else "指令", "awaken" if s.get("awakening", false) else "hint", 12)
	var cmd := String(s.get("command_explain", ""))
	if UiKit.command_plain(cmd) != "":
		UiKit.command(ci, c.position + Vector2(74, 22), cmd)
	else:
		UiKit.text(ci, c.position + Vector2(74, 27), "快捷栏释放", "accent", 12)
	var cd = s.get("cool_time_ms")
	var parts: Array[String] = []
	parts.append("冷却  %s" % ("%.1f 秒" % (float(cd) / 1000.0) if cd != null else "—"))
	parts.append("MP  %s" % (str(int(round(float(s["mp"])))) if s.get("mp") != null else "—"))
	var req = s.get("required_level")
	parts.append("学习等级  Lv%d" % (int(req) if req != null else 1))
	UiKit.text(ci, c.position + Vector2(4, 72), "      ".join(parts), "accent", 12)
	UiKit.stretch(ci, UiKit.WC, 70, Rect2(c.position + Vector2(0, 98), Vector2(c.size.x, 1)))
	var box := Rect2(c.position + Vector2(0, 108), Vector2(c.size.x, c.size.y - 108))
	UiKit.info_box(ci, box)
	UiKit.paragraph(ci, box.grow(-12), String(s.get("explain", "")).strip_edges(), "body", 12, 18.0)


## 快捷栏里的技能 → 单人键盘键位（显示键名角标）。
func _slot_keys() -> Dictionary:
	var out := {}
	var slots: Array = Data.quickslots(cid)
	var prof: Dictionary = Settings.binds.get("solo", {})
	for k in slots.size():
		var codes: Array = prof.get("s%d" % (k + 1), [])
		if not codes.is_empty():
			out[String(slots[k])] = int(codes[0])
	return out


## 超宽时截断加“…”。
static func _fit(s: String, w: float) -> String:
	if UiKit.text_width(s, 12) <= w:
		return s
	var out := s
	while out.length() > 1 and UiKit.text_width(out + "…", 12) > w:
		out = out.substr(0, out.length() - 1)
	return out + "…"
