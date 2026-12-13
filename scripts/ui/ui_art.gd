class_name UiArt
## 界面用的原版素材（assets_gen/img 图集）绘制工具。所有函数画在传入的 CanvasItem 上。
## 常用图集见 IMG_* 常量；帧号含义在开发文档 §6.4 有对照表。

const IMG_HUD := "interface2/hud/hud"                     # 0 底部 HUD 条 800×112；1 HP 球；2 MP 球；4/27/28 绿条；29/60 橙条
const IMG_TIME := "interface/pvptimecount"                # 0~9 计时数字；10 ′；11 ″；12 计时底板（右下角，640×480 时代偏移 495,364）
const IMG_GOLD := "interface/digit/gold"                  # 1~10 = 金色数字 0~9（伤害数字）
const IMG_WHITE := "interface/common/digit/white_stroke_small02"  # 0~9 白色描边小数字
const IMG_GREEN := "interface2/common/digit/result_admission"     # 0~9 绿色大数字（连击数）；10 “X”
const IMG_RESULT := "interface2/pvp/pvp_result/pvp_result"        # 9 失败（带字）；10 胜利！（带字）；38/39 胜利！；44/45 失败
const IMG_SMALLMAP := "interface/pvp/smallselectmap"      # 决斗场地图缩略图（data/maps.json 的 thumb）
const IMG_VS := "interface/pvp/school_pvp_vs"             # 0 VS
const IMG_COMBO := "common/etc/combo"                     # 0~9 蓝 / 11~20 黄 / 22~31 橙 连击数字，10/21/32 “连击数!”；
                                                          # 64~73 绿色小数字（总计 %）；84 暴击!!! 85 破招!! 86 背击!!；88~97 红色小数字 + 98 “伤害-”
const IMG_FAIR := "interface2/pvp/pvp_fair/pvp_fair"      # 10 “VS”（公平决斗场）
const IMG_CLASS := "interface2/classchange/classchange_cha/classchange_cha"  # 转职立绘（data/classes.json 的 portrait）


## 画一帧；at 为该帧图集偏移 (ox, oy) 之前的原点；scale 以原点缩放；返回实际绘制的矩形（帧不存在返回空 Rect2）。
static func frame(ci: CanvasItem, img: String, idx: int, at: Vector2, scale := 1.0, col := Color.WHITE, use_offset := true) -> Rect2:
	var f := Res.frame(img, idx)
	if f.is_empty():
		return Rect2()
	var r: Rect2 = f["region"]
	var off: Vector2 = f["offset"] if use_offset else Vector2.ZERO
	var dst := Rect2(at + off * scale, r.size * scale)
	ci.draw_texture_rect_region(f["tex"], dst, r, col)
	return dst


## 画帧的一部分（按比例从下往上 / 从左往右裁剪，血球、血条用）。
static func frame_part(ci: CanvasItem, img: String, idx: int, at: Vector2, ratio: float, vertical := true, col := Color.WHITE, stretch := Vector2.ONE) -> void:
	var f := Res.frame(img, idx)
	if f.is_empty() or ratio <= 0.0:
		return
	var r: Rect2 = f["region"]
	ratio = clampf(ratio, 0.0, 1.0)
	if vertical:
		var h := r.size.y * ratio
		var src := Rect2(r.position.x, r.position.y + r.size.y - h, r.size.x, h)
		ci.draw_texture_rect_region(f["tex"], Rect2(at + Vector2(0, (r.size.y - h) * stretch.y), Vector2(r.size.x * stretch.x, h * stretch.y)), src, col)
	else:
		var w := r.size.x * ratio
		ci.draw_texture_rect_region(f["tex"], Rect2(at, Vector2(w * stretch.x, r.size.y * stretch.y)), Rect2(r.position, Vector2(w, r.size.y)), col)


static func frame_size(img: String, idx: int) -> Vector2:
	var f := Res.frame(img, idx)
	return (f["region"] as Rect2).size if not f.is_empty() else Vector2.ZERO


## 用数字图集画整数。zero = “0” 所在帧号（后面依次是 1~9）；align：-1 左对齐，0 居中，1 右对齐；返回总宽度。
static func number(ci: CanvasItem, img: String, zero: int, value: int, at: Vector2, align := 0, scale := 1.0, col := Color.WHITE, spacing := -1.0) -> float:
	var s := str(maxi(0, value))
	var widths: Array[float] = []
	var total := 0.0
	for ch in s:
		var w := frame_size(img, zero + int(ch)).x * scale + spacing * scale
		widths.append(w)
		total += w
	var x := at.x - (total / 2.0 if align == 0 else (total if align > 0 else 0.0))
	for i in s.length():
		frame(ci, img, zero + int(s[i]), Vector2(x, at.y), scale, col, false)
		x += widths[i]
	return total


## 技能图标（skills.json 的 icon = [IMG, 正常帧, IMG, 灰色帧]）。gray=true 画灰色帧。
static func skill_icon(ci: CanvasItem, skill_data: Dictionary, at: Vector2, size := 28.0, gray := false, col := Color.WHITE) -> bool:
	var ic = skill_data.get("icon")
	if not ic is Array or ic.size() < 2:
		return false
	var img := String(ic[2] if gray and ic.size() >= 4 else ic[0]).replace("\\", "/").to_lower().trim_suffix(".img")
	var idx := int(ic[3] if gray and ic.size() >= 4 else ic[1])
	var f := Res.frame(img, idx)
	if f.is_empty():
		return false
	ci.draw_texture_rect_region(f["tex"], Rect2(at, Vector2(size, size)), f["region"], col)
	return true


## 职业立绘（classchange 转职图），按高度 h 缩放，底边中点对齐 foot；flip 水平翻转。
static func portrait(ci: CanvasItem, class_info: Dictionary, foot: Vector2, h: float, flip := false, col := Color.WHITE) -> void:
	var pt: Dictionary = class_info.get("portrait", {})
	var f := Res.frame(String(pt.get("img", IMG_CLASS)), int(pt.get("idx", -1)))
	if f.is_empty():
		return
	var r: Rect2 = f["region"]
	var sc := h / r.size.y
	var size := r.size * sc
	var dst := Rect2(foot - Vector2(size.x / 2.0, size.y), size)
	if flip:
		ci.draw_set_transform(Vector2(foot.x * 2.0, 0), 0.0, Vector2(-1, 1))
	ci.draw_texture_rect_region(f["tex"], dst, r, col)
	if flip:
		ci.draw_set_transform(Vector2.ZERO)


## 立绘裁出头部画进矩形 r。裁剪框取 classes.json 的 portrait.head = [中心 x, 中心 y, 边长]（立绘帧内像素，
## 各职业姿势不同，脸的位置要逐个指定）；没有时退回图上方居中的正方形。
static func portrait_head(ci: CanvasItem, class_info: Dictionary, r: Rect2, flip := false) -> void:
	var pt: Dictionary = class_info.get("portrait", {})
	var f := Res.frame(String(pt.get("img", IMG_CLASS)), int(pt.get("idx", -1)))
	if f.is_empty():
		return
	var src: Rect2 = f["region"]
	var crop := Rect2(src.position.x + src.size.x * 0.34, src.position.y + src.size.y * 0.02, src.size.x * 0.42, src.size.x * 0.42)
	var hd = pt.get("head")
	if hd is Array and hd.size() == 3:
		var side := float(hd[2])
		crop = Rect2(src.position + Vector2(float(hd[0]), float(hd[1])) - Vector2(side, side) * 0.5, Vector2(side, side))
		crop = crop.intersection(src)
	if flip:
		ci.draw_set_transform(Vector2(r.position.x * 2.0 + r.size.x, 0), 0.0, Vector2(-1, 1))
	ci.draw_texture_rect_region(f["tex"], r, crop)
	if flip:
		ci.draw_set_transform(Vector2.ZERO)
