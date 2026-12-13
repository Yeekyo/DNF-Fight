class_name AniLayer
extends Node2D
## 绘制一个 ani 帧里的一张图（一个图层）。原点 = 角色脚底（或特效原点），朝右；朝左由父节点 scale.x = -1 镜像。
## 绘制位置 = 帧 pos + 图集帧偏移 (ox, oy)；[IMAGE RATE] / [IMAGE ROTATE] 以图片中心为轴（估，待对照录像）；
## [RGBA] 乘色；[GRAPHIC EFFECT] 切换混合模式。

enum Fx { NONE = 0, DODGE = 1, LINEARDODGE = 2, DARK = 3, XOR = 4, MONOCHROME = 5, SPACEDISTORT = 6 }

static var _mat_add: CanvasItemMaterial
static var _mat_mul: CanvasItemMaterial

var img := ""
var idx := -1
var fr: Dictionary = {}
var tint := Color.WHITE
var effect_mat: Material = null   # 异常状态效果层（StatusFx 的着色材质）；原版不作用于叠加（LINEARDODGE）图层


static func material_for(fx: int) -> Material:
	if _mat_add == null:
		_mat_add = CanvasItemMaterial.new()
		_mat_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_mat_mul = CanvasItemMaterial.new()
		_mat_mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	match fx:
		Fx.DODGE, Fx.LINEARDODGE:
			return _mat_add
		Fx.DARK:
			return _mat_mul
	return null


## 设置要画的图与帧；img 为空或 idx < 0 时不画。
func show_frame(img_path: String, i: int, frame: Dictionary) -> void:
	if img_path == img and i == idx and frame == fr:
		return
	img = img_path
	idx = i
	fr = frame
	_apply_material()
	var smooth := frame.has("rate") or frame.has("rot")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	queue_redraw()


func set_effect(m: Material) -> void:
	if m != effect_mat:
		effect_mat = m
		_apply_material()


func _apply_material() -> void:
	var fx := int(fr.get("fx", 0))
	material = effect_mat if effect_mat != null and fx == Fx.NONE else material_for(fx)


func clear() -> void:
	if img != "":
		img = ""
		idx = -1
		fr = {}
		queue_redraw()


func _draw() -> void:
	if img == "" or idx < 0:
		return
	var f := Res.frame(img, idx)
	if f.is_empty():
		return
	var p: Array = fr.get("pos", [0, 0])
	var region: Rect2 = f["region"]
	var tl: Vector2 = Vector2(float(p[0]), float(p[1])) + (f["offset"] as Vector2)
	var col := tint
	var rgba = fr.get("rgba")
	if rgba is Array and rgba.size() == 4:
		col *= Color8(int(rgba[0]), int(rgba[1]), int(rgba[2]), int(rgba[3]))
	var rate = fr.get("rate")
	var rot := float(fr.get("rot", 0.0))
	if rate is Array or rot != 0.0:
		# 原版 IMAGE_RATE / IMAGE_ROTATE 以动画原点（人物脚底点，本节点的 (0,0)）为中心缩放 / 翻转 / 旋转，旋转正值为逆时针：
		# 纸娃娃各图层共用同一原点，变换后仍对齐（空袭倒立、旋风腿翻转、流心斜劈与受击框吻合，2026-12-12 离线核对）。
		var sc := Vector2(float(rate[0]), float(rate[1])) if rate is Array else Vector2.ONE
		draw_set_transform(Vector2.ZERO, -rot, sc)
		draw_texture_rect_region(f["tex"], Rect2(tl, region.size), region, col)
		draw_set_transform(Vector2.ZERO)
	else:
		draw_texture_rect_region(f["tex"], Rect2(tl, region.size), region, col)
