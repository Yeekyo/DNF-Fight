extends "res://scripts/ui/screen_base.gd"
## 首页（DESIGN.md §6.1，方案 C「职业群像」）：转职界面底图 + 4 职业转职立绘并排（左两人朝右、右两人翻转朝左），
## 顶部原版 DnF「Give me fight」齿轮 Logo（interface2/nowloading/nowloading 第 0 帧）+「决斗场」横幅，底部“按 [X] 开始”闪烁。
## 立绘和 Logo 是手绘平滑图，放在线性过滤的子节点里缩放（DESIGN.md §1 的例外）；文字仍是点阵字。

const LOGO := "interface2/nowloading/nowloading"
const LOGO_SCALE := 1.5
const ORDER := ["gunner_ranger", "swordman_weaponmaster", "fighter_striker", "mage_elementalist"]
const XS := [140.0, 300.0, 500.0, 660.0]   # 立绘中心 x
const ART_H := 400.0                        # 立绘高度（底边贴屏幕底）
const SLIDE := 0.6                          # 开场立绘从两侧滑入的时长（秒）

var _art: Node2D


func _ready() -> void:
	super._ready()
	hints = []
	_art = Node2D.new()
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_art.show_behind_parent = true   # 画在本节点（文字）下面
	_art.draw.connect(_draw_art)
	add_child(_art)
	Sfx.music("intro")


func _process(d: float) -> void:
	t += 1
	time += d
	if t > 20 and Inputs.menu("back") and Settings.esc_exits_fullscreen():   # 全屏时 Esc 先退出全屏
		Sfx.play("ui_back")
		return
	if t > 20 and (Inputs.menu("ok") or Inputs.menu("back")):
		Sfx.play("ui_ok")
		Game.goto("menu")
		return
	queue_redraw()
	_art.queue_redraw()


func _draw_art() -> void:
	UiKit.prep_bg(_art)
	# 立绘群像：从外侧滑入、淡入
	var k := clampf(time / SLIDE, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	for i in ORDER.size():
		var info: Dictionary = Data.classes.get(ORDER[i], {})
		var pt: Dictionary = info.get("portrait", {})
		var f := Res.frame(String(pt.get("img", UiArt.IMG_CLASS)), int(pt.get("idx", -1)))
		if f.is_empty():
			continue
		var r: Rect2 = f["region"]
		var size := r.size * (ART_H / r.size.y)
		var from := -120.0 if i < 2 else 120.0
		var cx: float = XS[i] + from * (1.0 - e)
		var dst := Rect2(Vector2(cx - size.x / 2.0, 600.0 - ART_H), size)
		if i >= 2:   # 右边两人绕自身中心水平镜像，朝向中间（负宽度矩形在 Godot 里不会翻转，只会错位）
			_art.draw_set_transform(Vector2(cx * 2.0, 0), 0.0, Vector2(-1, 1))
		_art.draw_texture_rect_region(f["tex"], dst, r, Color(1, 1, 1, e))
		_art.draw_set_transform(Vector2.ZERO)
	# 上下压暗（代码绘制：让 Logo 和提示文字可读）
	_vgrad(_art, 0.0, 260.0, 0.78, 0.0)
	_vgrad(_art, 420.0, 600.0, 0.0, 0.9)
	# Logo
	var lf := Res.frame(LOGO, 0)
	if not lf.is_empty():
		var ls: Vector2 = (lf["region"] as Rect2).size * LOGO_SCALE
		_art.draw_texture_rect_region(lf["tex"], Rect2(Vector2(400 - ls.x / 2.0, 6), ls), lf["region"])
	# 「决斗场」横幅底：中间深、两端透明
	var pts := PackedVector2Array([Vector2(70, 172), Vector2(400, 172), Vector2(730, 172), Vector2(730, 212), Vector2(400, 212), Vector2(70, 212)])
	var cols := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.67), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.67), Color(0, 0, 0, 0)])
	_art.draw_polygon(PackedVector2Array([pts[0], pts[1], pts[4], pts[5]]), PackedColorArray([cols[0], cols[1], cols[4], cols[5]]))
	_art.draw_polygon(PackedVector2Array([pts[1], pts[2], pts[3], pts[4]]), PackedColorArray([cols[1], cols[2], cols[3], cols[4]]))


static func _vgrad(ci: CanvasItem, y0: float, y1: float, a0: float, a1: float) -> void:
	var c0 := Color(0, 0, 0, a0)
	var c1 := Color(0, 0, 0, a1)
	ci.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(800, y0), Vector2(800, y1), Vector2(0, y1)]),
		PackedColorArray([c0, c0, c1, c1]))


func draw_screen() -> void:
	UiKit.title_text(self, Vector2(0, 180), "决 斗 场", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	if time > SLIDE and fmod(time - SLIDE, 1.0) < 0.5:   # 0.5 秒亮 / 0.5 秒灭
		var w1 := UiKit.text_width("按", 12)
		var w2 := UiKit.text_width("开始", 12)
		var total := w1 + 6 + UiKit.CAP_W + 6 + w2
		var x := (800.0 - total) / 2.0
		UiKit.text(self, Vector2(x, 554), "按", "body", 12)
		UiKit.keycap(self, Vector2(x + w1 + 6, 548), "X")
		UiKit.text(self, Vector2(x + w1 + 6 + UiKit.CAP_W + 6, 554), "开始", "body", 12)
	if Settings.is_fullscreen():   # 全屏时提示可用 Esc 退出（常亮，不随“按 X 开始”闪烁）
		UiKit.text(self, Vector2(0, 554), "Esc 退出全屏", "hint", 12, HORIZONTAL_ALIGNMENT_RIGHT, 780)
	UiKit.text(self, Vector2(0, 582), "60 版 · 公平决斗场 · 单机还原　　仅供学习使用 · 资源版权归原权利人所有 · 不得用于商业用途", "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, 800)
