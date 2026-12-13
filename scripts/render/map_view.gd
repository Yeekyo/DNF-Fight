class_name MapView
extends Node2D
## 原版决斗场地图画面（DnfMap）。各图层是子节点，按镜头 x 和各自的视差比例横向滚动，镜头 y 纵向滚动。
## 坐标见 dnf_map.gd：地砖画布顶端 = bg_pos − 镜头y；[animation] / 物件放在 (x, y − z + DRAW_DY)（相对地砖画布顶端）。
## 图层与绘制顺序（z_index）：
##   distantback 远景（far sight scroll%）→ middleback 中景（middle sight scroll%）→ closeback → 地砖 → bottom 贴地
##   → normal：与角色一起按纵深 y 排序（z = y×2，和 WorldView 相同）→ close 前景（near sight scroll%）
## [background animation]：锚点 (k × 图宽, 0) 横向平铺铺满地图；[animation] / [passive object]：放在 (x, y − z)。
## 地图动画一律循环播放。有玩法的物件（陷阱、可破坏物件、图腾等 .act 物件、妖精生成器，见 DnfMapObject.kind_for）
## 不在这里画，由 WorldView 按 DnfMapObject 的状态画。

const Z_FAR := -4000
const Z_MIDDLE := -3900
const Z_CLOSEBACK := -3800
const Z_TILES := -3700
const Z_BOTTOM := -3600
const Z_CLOSE := 4050

var map: DnfMap
var layers := {}     # 名称 → Node2D
var _tiles: Node2D


func setup(m: DnfMap) -> void:
	map = m
	for k in ["far", "middle", "closeback", "tiles", "bottom", "normal", "close"]:
		var n := Node2D.new()
		n.name = k
		add_child(n)
		layers[k] = n
	layers["far"].z_index = Z_FAR
	layers["middle"].z_index = Z_MIDDLE
	layers["closeback"].z_index = Z_CLOSEBACK
	layers["tiles"].z_index = Z_TILES
	layers["bottom"].z_index = Z_BOTTOM
	layers["close"].z_index = Z_CLOSE
	_tiles = layers["tiles"]
	_tiles.draw.connect(_draw_tiles)
	for b in m.bg_anims:
		_add_bg(b)
	for a in m.anims:
		_add_ani(a["ani"], a["layer"], Vector2(a["x"], a["y"] - a["z"] + DnfMap.DRAW_DY), a["y"])
	for o in m.objects:
		if o["ani"] != "":
			_add_ani(o["ani"], o["layer"], Vector2(o["x"], o["y"] - o["z"] + DnfMap.DRAW_DY), o["y"])
	# 地图 [NPC]（死亡之塔的死神德莱弗斯）：站立动画放在地图物件层，与角色按纵深排序，不参与判定；[left] 面朝左
	for n in m.npcs:
		if String(n.get("ani", "")) != "":
			var v := _add_ani(n["ani"], "[normal]", Vector2(n["x"], n["y"] - n["z"] + DnfMap.DRAW_DY), n["y"])
			if v != null and String(n["side"]) == "[left]":
				v.facing = -1
	set_camera(0.0)


func _layer_node(layer: String) -> Node2D:
	match layer:
		"[distantback]":
			return layers["far"]
		"[middleback]":
			return layers["middle"]
		"[closeback]":
			return layers["closeback"]
		"[bottom]":
			return layers["bottom"]
		"[close]":
			return layers["close"]
	return layers["normal"]


## sort_y：纵深排序用的地图 y（与角色 pos.y 同一套坐标）。
func _add_ani(path: String, layer: String, at: Vector2, sort_y := 0.0) -> AniView:
	var d := AniLib.load_raw(path)
	if d.is_empty():
		return null
	var v := AniView.new()
	v.autoplay = true
	v.play_data(d, 1)
	v.position = at
	var parent := _layer_node(layer)
	if parent == layers["normal"]:
		v.z_index = clampi(int(sort_y) * 2, -3000, 4000)  # 与角色同一套纵深排序
		v.z_as_relative = false
	v.fx_parent = parent
	parent.add_child(v)
	return v


## 背景动画：按第一帧图宽横向平铺，覆盖“地图宽度 × 视差比例 + 一屏”。
func _add_bg(b: Dictionary) -> void:
	var d := AniLib.load_raw(b["ani"])
	if d.is_empty():
		return
	var w := 0.0
	for f in d["frames"]:
		var im = f.get("img")
		if im is Array:
			var fr := Res.frame(String(im[0]), int(im[1]))
			if not fr.is_empty():
				w = (fr["region"] as Rect2).size.x
				break
	if w < 16.0:
		return
	var node := _layer_node(b["layer"])
	var span := map.width * _scroll_of(node) / 100.0 + 800.0
	var k := -1
	while k * w < span + w:
		var v := AniView.new()
		v.autoplay = true
		v.play_data(d, 1)
		v.position = Vector2(k * w, 0)
		v.fx_parent = node
		node.add_child(v)
		k += 1


func _scroll_of(node: Node2D) -> float:
	if node == layers["far"]:
		return map.scroll["far"]
	if node == layers["middle"]:
		return map.scroll["middle"]
	if node == layers["close"]:
		return map.scroll["near"]
	return 100.0


## 死亡之塔层数标识牌（DTdeco_banner）：底图是 basic motion（随地图物件画出），数字用 obj 的 [etc motion] DTdeco_banner_0~9
## （帧偏移 (−12, −67) 已在 ani 里，单个数字居中）；两位数时十位左移、个位右移各 11px（估，原版没有排版数据）。
const BANNER_DIGIT := "map/deadtower/animation/dtdeco_banner_%d.ani"
const BANNER_DIGIT_DX := 11.0


func set_floor_number(n: int) -> void:
	var digits := str(n)
	for b in map.banners:
		for k in digits.length():
			var dx := 0.0 if digits.length() == 1 else (-BANNER_DIGIT_DX if k == 0 else BANNER_DIGIT_DX)
			_add_ani(BANNER_DIGIT % int(digits[k]), "[normal]", Vector2(b.x + dx, b.y + DnfMap.DRAW_DY), b.y + 1.0)


## 镜头：cam_x 为左边缘的世界 x，cam_y 为纵向滚动量（向下为正）。
func set_camera(cam_x: float, cam_y := 0.0) -> void:
	for k in layers:
		var n: Node2D = layers[k]
		var sc := _scroll_of(n) / 100.0
		n.position = Vector2(-roundf(cam_x * sc), roundf(map.bg_pos - cam_y * sc))


func _draw_tiles() -> void:
	for i in map.tiles.size():
		var t: Dictionary = map.tiles[i]
		var f := Res.frame(t["img"], int(t["idx"]))
		if f.is_empty():
			continue
		var r: Rect2 = f["region"]
		var at := Vector2(i * DnfMap.TILE_W, -float(t.get("img_pos", 0.0)))
		_tiles.draw_texture_rect_region(f["tex"], Rect2(at + f["offset"], r.size), r)
		_extend_tile_down(f, at + f["offset"])


## 地砖画布只有 480 高，而角色按录像校准的坐标会站到画布下沿以下约 70px（镜头下移后露出黑底）。
## 把地砖最下面 EXT_STRIP 像素交替“镜像 / 正向”往下铺 EXT_TOTAL，接缝两侧对称、无断层（代码补画，不影响走位判定）。
const EXT_STRIP := 64.0
const EXT_TOTAL := 240.0


func _extend_tile_down(f: Dictionary, top_left: Vector2) -> void:
	var r: Rect2 = f["region"]
	var h := minf(EXT_STRIP, r.size.y)
	var src := Rect2(r.position.x, r.end.y - h, r.size.x, h)
	var bottom := top_left.y + r.size.y
	var y := bottom
	var k := 0
	while y < bottom + EXT_TOTAL:
		if k % 2 == 0:   # 镜像：以 y 为轴上下翻转
			_tiles.draw_set_transform(Vector2(0, y * 2.0), 0.0, Vector2(1, -1))
			_tiles.draw_texture_rect_region(f["tex"], Rect2(top_left.x, y - h, r.size.x, h), src)
			_tiles.draw_set_transform(Vector2.ZERO)
		else:
			_tiles.draw_texture_rect_region(f["tex"], Rect2(top_left.x, y, r.size.x, h), src)
		y += h
		k += 1
