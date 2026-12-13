extends Node2D
## 动作查看器：逐帧浏览原版 ani（角色动作 + 投射物 / 特效），显示攻击框（红）、受击框（蓝）和帧数据。
## ↑↓ 选动作  PgUp/PgDn 翻页  ←→ 单帧（自动暂停）  空格 播放/暂停  Enter 从头播放
## Tab 换职业  F 换朝向  B 判定框  P 决斗场版本/原版  Z 放大  M 音效  Esc 返回

const LIST_X := 8.0
const LIST_Y := 52.0
const ROW_H := 15.0
const ROWS := 26
const FOOT := Vector2(545, 400)

var cls_idx := 0
var cid := ""
var anis: Array[String] = []
var sel := 0
var top := 0
var playing := true
var facing := 1
var show_boxes := true
var prefer_pvp := true
var zoom := 1.0
var sound_on := true
var used_by := {}             # ani rel → [技能名]
var cur_rel := ""
var cur_data := {}

var stage: Node2D
var view: AniView
var overlay: Node2D
var _last_index := -1


func _ready() -> void:
	stage = Node2D.new()
	stage.position = FOOT
	add_child(stage)
	overlay = Node2D.new()
	overlay.z_index = 100
	stage.add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	cls_idx = max(0, Data.class_order.find(Game.match_cfg.get("p1", "")))
	_load_class()


func _load_class() -> void:
	cid = Data.class_order[cls_idx]
	anis.clear()
	_scan("res://dnf/%s/data/ani" % cid, "")
	anis.sort_custom(func(a, b): return (a.begins_with("po/") and not b.begins_with("po/")) or (a.begins_with("po/") == b.begins_with("po/") and a < b))
	used_by.clear()
	for s in DnfData.skills(cid).values():
		for a in s.get("anis", []):
			if not used_by.has(a):
				used_by[a] = []
			used_by[a].append(s.get("name", s.get("key", "")))
	for m in ["stay", "move", "dash", "jump", "jumpattack", "dashattack", "damage1", "damage2", "down", "overturn", "sit"]:
		var rel: String = "animation/" + m
		if anis.has(rel) and not used_by.has(rel):
			used_by[rel] = ["基础动作"]
	if view:
		view.queue_free()
	view = AniView.new()
	view.set_class(cid)
	view.fx_parent = stage
	stage.add_child(view)
	stage.move_child(view, 0)
	sel = clampi(anis.find("animation/stay"), 0, max(0, anis.size() - 1))
	top = max(0, sel - ROWS / 2)
	_load_ani()


func _scan(dir: String, prefix: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		var name := f.trim_suffix(".remap")
		if name.ends_with(".json") and not name.contains(".[pvp]"):
			anis.append(prefix + name.trim_suffix(".json"))
	for sub in d.get_directories():
		_scan(dir.path_join(sub), prefix + sub + "/")


func _load_ani() -> void:
	if anis.is_empty():
		return
	cur_rel = anis[sel]
	cur_data = DnfData.ani(cid, cur_rel, prefer_pvp)
	view.ani = DnfAni.new(cur_data, cur_rel)
	view.ani.loop = true
	_last_index = -1
	for c in stage.get_children():
		if c is AniView and c != view:
			c.queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or not e.pressed:
		return
	var k: int = e.keycode
	var n := anis.size()
	match k:
		KEY_UP:
			sel = (sel - 1 + n) % n; _load_ani()
		KEY_DOWN:
			sel = (sel + 1) % n; _load_ani()
		KEY_PAGEUP:
			sel = max(0, sel - ROWS); _load_ani()
		KEY_PAGEDOWN:
			sel = min(n - 1, sel + ROWS); _load_ani()
		KEY_LEFT, KEY_RIGHT:
			playing = false
			var a := view.ani
			a.set_frame((a.index + (1 if k == KEY_RIGHT else -1) + a.frame_count()) % a.frame_count())
		KEY_SPACE:
			playing = not playing
		KEY_ENTER, KEY_KP_ENTER:
			view.ani.set_frame(0); _last_index = -1; playing = true
		KEY_TAB:
			cls_idx = (cls_idx + (Data.class_order.size() - 1 if e.shift_pressed else 1)) % Data.class_order.size()
			_load_class()
		KEY_F:
			facing = -facing
		KEY_B:
			show_boxes = not show_boxes
		KEY_P:
			prefer_pvp = not prefer_pvp; _load_ani()
		KEY_Z:
			zoom = 2.0 if zoom == 1.0 else 1.0
		KEY_M:
			sound_on = not sound_on
		KEY_ESCAPE, KEY_BACKSPACE:
			Game.goto("menu")
			return
	top = clampi(top, max(0, sel - ROWS + 1), sel)
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if view == null or view.ani == null:
		return
	var a := view.ani
	if playing and a.is_valid():
		a.advance(delta * 1000.0)
	if a.index != _last_index:
		_last_index = a.index
		if sound_on and playing and a.sound() != "":
			Sfx.play_dnf(a.sound())
	view.facing = facing
	stage.scale = Vector2(zoom, zoom)
	overlay.queue_redraw()
	queue_redraw()


func _draw_overlay() -> void:
	overlay.draw_line(Vector2(-150, 0), Vector2(150, 0), Color(1, 1, 1, 0.25))
	overlay.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 0, 0.8))
	if not show_boxes or view.ani == null:
		return
	var fr := view.ani.frame()
	for b in fr.get("dmg", []):
		overlay.draw_rect(DnfBox.screen_rect(DnfBox.to_world(b, Vector3.ZERO, facing)), Color(0.3, 0.6, 1, 0.9), false, 1.0)
	for b in fr.get("atk", []):
		overlay.draw_rect(DnfBox.screen_rect(DnfBox.to_world(b, Vector3.ZERO, facing)), Color(1, 0.2, 0.2, 0.95), false, 1.0)


## 调试工具：只统一窗口 / 面板 / 文字样式（DESIGN.md §6.10），不画场景背景。
func _draw() -> void:
	draw_rect(Rect2(0, 0, 800, 600), Color("#101410"))
	UiKit.panel(self, Rect2(2, 2, 260, 596))
	var c: Dictionary = Data.classes[cid]
	UiKit.title_text(self, Vector2(LIST_X, 8), "动作查看器 · %s  (%d)" % [c["name"], anis.size()], 12)
	UiKit.text(self, Vector2(LIST_X, 26), "Tab 换职业  ↑↓ 选择  PgUp/PgDn 翻页", "hint", 12)
	for i in range(top, min(anis.size(), top + ROWS)):
		var y := LIST_Y + (i - top + 1) * ROW_H - 12.0
		var rel: String = anis[i]
		if i == sel:
			UiKit.highlight(self, Rect2(4, y - 2, 254, ROW_H + 2), Time.get_ticks_msec() / 1000.0)
		var style := "body" if used_by.has(rel) else "hint"
		if rel.begins_with("po/"):
			style = "blue" if used_by.has(rel) else "hint"
		if i == sel:
			style = "accent"
		UiKit.text(self, Vector2(LIST_X, y), rel.trim_prefix("animation/"), style, 12)
	if view == null or view.ani == null or not view.ani.is_valid():
		return
	var a := view.ani
	var fr := a.frame()
	var lines: Array[String] = []
	var src := String(cur_data.get("src", ""))
	lines.append("%s%s" % [src, "   [决斗场版本]" if src.contains("[pvp]") else ("   (有决斗场版本，P 切换)" if cur_data.get("pvp_variant") else "")])
	lines.append("技能：%s" % "、".join(used_by.get(cur_rel, ["—"])))
	var im = fr.get("img", [])
	var dt: String = ["", "  霸体", "  无敌"][clampi(a.damage_type(), 0, 2)]
	lines.append("帧 %d / %d   delay %d ms   %s / %s ms   img %s%s" % [a.index, a.frame_count() - 1, int(fr.get("delay", 0)),
		str(int(a.elapsed_ms())), str(int(a.total_ms())), str(im[1]) if im is Array and im.size() > 1 else "—", dt])
	var extra: Array[String] = []
	for key in ["flag", "sound", "fx", "rate", "rot", "rgba"]:
		if fr.has(key):
			extra.append("%s=%s" % [key, str(fr[key])])
	if not cur_data.get("als", []).is_empty():
		extra.append("als %d 层" % AniLib.als_entries(cur_data).size())
	lines.append("  ".join(extra))
	lines.append("攻击框 %d  受击框 %d   %s" % [fr.get("atk", []).size(), fr.get("dmg", []).size(), "播放中" if playing else "暂停"])
	lines.append("←→ 单帧  空格 播放/暂停  Enter 重播  F 朝向  B 判定框  P 版本  Z 放大  M 音效  Esc 返回")
	var box := Rect2(266, 466, 530, 130)
	UiKit.info_box(self, box)
	for i in lines.size():
		UiKit.text(self, box.position + Vector2(10, 9 + i * 19), lines[i], "body" if i < 5 else "hint", 12)
