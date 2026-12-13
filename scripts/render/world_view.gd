class_name WorldView
extends Node2D
## DnfWorld 的画面：为每个角色 / 投射物建 AniView，按纵深排序，画影子和（可选）判定框。
## 和 DnfWorld 使用同一坐标系（屏幕 = (x, y − z)），放在 DnfWorld 的同级、位置跟随它。
## 地图物件（DnfMapObject）也在这里画：[bottom] 图层的贴地（毒池）画在角色下面，其余和角色一起按纵深排序；
## 物件事件（world.map_fx）：碎片粒子（原版 .ptl：动画、数量、寿命、重力、初速、生成范围）、受击抖动、妖精的心飞向拾取者。

const Z_BOTTOM := -3600     # 与 MapView 的 bottom 图层相同

var world: DnfWorld
var show_boxes := false
var views := {}               # instance id → AniView
var _shadow: Node2D
var _actors: Node2D
var _overlay: Node2D
var _parts: Array = []      # 粒子 / 飞行特效：{view, pos, vel, gravity, life, target}
var _shake := {}            # 地图物件 id → 剩余抖动秒数


func _init(w: DnfWorld = null) -> void:
	world = w
	_shadow = Node2D.new()
	_actors = Node2D.new()
	_overlay = Node2D.new()
	add_child(_shadow)
	add_child(_actors)
	add_child(_overlay)
	_shadow.draw.connect(_draw_shadows)
	_overlay.draw.connect(_draw_boxes)
	if w != null:
		w.map_fx.connect(_on_map_fx)
		w.fx.connect(_on_fx)


func _process(_d: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	position = world.position
	var alive := {}
	var ents: Array = world.chars + world.objects + world.ghosts   # ghosts：近身命中的子弹残留显示
	for m in world.map_objs:
		ents.append(m)
		ents.append_array(m.parts)
	for e in ents:
		var id: int = e.get_instance_id()
		alive[id] = true
		var v: AniView = views.get(id)
		if v == null or not is_instance_valid(v):
			v = AniView.new()
			v.source = e
			v.fx_parent = _actors
			if e is DnfCharacter:
				v.set_class(e.cid, e.weapon_type)
			elif e.get("appearance_cid") != null and e.appearance_cid != "":
				v.set_class(e.appearance_cid)  # 分身：用职业外观画
			_actors.add_child(v)
			views[id] = v
		# 纵深排序：y 越大越靠前；投射物与同 y 的角色相比画在前面
		if e is DnfMapObject:
			v.z_index = Z_BOTTOM + e.z_bias if e.layer == "[bottom]" else clampi(int(e.pos.y) * 2 + e.z_bias, -4000, 4000)
			var sh: float = _shake.get(e.get_instance_id(), 0.0)
			v.offset_px = Vector2(sin(sh * 90.0) * 3.0, 0) if sh > 0.0 else Vector2.ZERO
		else:
			v.z_index = clampi(int(e.pos.y) * 2 + (1 if e is DnfPassiveObject else 0), -4000, 4000)
	for id in views.keys():
		if not alive.has(id):
			var v = views[id]
			if is_instance_valid(v):
				v.queue_free()
			views.erase(id)
	_update_parts(_d)
	for k in _shake.keys():
		_shake[k] = _shake[k] - _d
		if _shake[k] <= 0.0:
			_shake.erase(k)
	_shadow.queue_redraw()
	if show_boxes:
		_overlay.queue_redraw()
	elif _overlay.visible:
		_overlay.queue_redraw()
	_overlay.visible = show_boxes


# ------------------------------------------------------------------ 地图物件事件
func _on_map_fx(kind: String, obj, extra: Dictionary) -> void:
	match kind:
		"hit":
			_shake[obj.get_instance_id()] = 0.15
		"particle":
			_spawn_ptl(extra.get("ptl", {}), obj.pos, String(extra.get("cid", "common")))
		"fairy":
			var tgt = extra.get("target")
			var heart := String(extra.get("heart", ""))
			if heart != "":   # 心形从妖精飞向拾取者（估：0.4 秒）
				_spawn_part(heart, obj.pos, Vector3.ZERO, 0.0, 0.4, tgt)
			var ef := String(extra.get("ef", ""))
			if ef != "" and tgt != null:
				var d := _ani_data(ef)
				if not d.is_empty():
					var e := AniView.new()
					e.autoplay = true
					e.free_on_end = true
					e.play_data(d, 0)
					e.position = Vector2(tgt.pos.x, tgt.pos.y - tgt.pos.z)
					e.z_index = clampi(int(tgt.pos.y) * 2 + 2, -4000, 4000)
					_actors.add_child(e)


static func _ani_data(rel: String, cid := "common") -> Dictionary:
	return DnfData.ani(cid, rel) if rel != "" else {}


## 原版 .ptl 粒子：在物件位置的 area 范围内随机生成 count 个，向左右随机飞出、受重力，落地或到寿命消失。
func _spawn_ptl(ptl: Dictionary, at: Vector3, cid := "common") -> void:
	var anis: Array = ptl.get("anis", [])
	if anis.is_empty():
		return
	var area: Array = ptl.get("area", [0, 0, 0])
	for i in int(ptl.get("count", 1)):
		var p := at + Vector3(randf_range(-0.5, 0.5) * float(area[0]), randf_range(-0.5, 0.5) * float(area[1]), randf() * float(area[2]))
		var vel := Vector3(randf_range(-1.0, 1.0) * float(ptl.get("vx", 0)), 0, float(ptl.get("vz", 0)) * randf_range(0.6, 1.4))
		_spawn_part(String(anis[randi() % anis.size()]), p, vel, float(ptl.get("gravity", 0)), float(ptl.get("life_ms", 500)) / 1000.0, null, cid)


func _spawn_part(rel: String, at: Vector3, vel: Vector3, gravity: float, life: float, target = null, cid := "common") -> void:
	var d := _ani_data(rel, cid)
	if d.is_empty():
		return
	var v := AniView.new()
	v.autoplay = true
	v.play_data(d, 1)
	_actors.add_child(v)
	_parts.append({"view": v, "pos": at, "from": at, "vel": vel, "gravity": gravity, "life": life, "t": 0.0, "target": target})


func _update_parts(dt: float) -> void:
	for p in _parts.duplicate():
		var v: AniView = p["view"]
		p["t"] += dt
		if not is_instance_valid(v) or p["t"] >= p["life"]:
			if is_instance_valid(v):
				v.queue_free()
			_parts.erase(p)
			continue
		var tgt = p["target"]
		if tgt != null and is_instance_valid(tgt):   # 飞向目标胸口
			var k: float = clampf(p["t"] / p["life"], 0.0, 1.0)
			p["pos"] = (p["from"] as Vector3).lerp(tgt.pos + Vector3(0, 0, 60), k * k)
		else:
			p["vel"].z -= p["gravity"] * dt
			p["pos"] += p["vel"] * dt
			if p["pos"].z < 0.0:   # [landing type] vanish
				v.queue_free()
				_parts.erase(p)
				continue
		v.position = Vector2(p["pos"].x, p["pos"].y - p["pos"].z)
		v.z_index = clampi(int(p["pos"].y) * 2 + 3, -4000, 4000)


## 在实体当前位置播放一次独立特效动画（播完自动删除），画在实体前面。
func play_effect(src, ani_path: String) -> void:
	var v: AniView = views.get(src.get_instance_id())
	var d := AniLib.load_raw(ani_path)
	if v == null or not is_instance_valid(v) or d.is_empty():
		return
	var e := AniView.new()
	e.autoplay = true
	e.free_on_end = true
	e.facing = v.facing
	e.position = v.position
	e.z_index = v.z_index + 1
	e.play_data(d, 0)
	_actors.add_child(e)


## 内核请求的一次性特效（world.fx）：在世界坐标 at 播放 ani，播完删除；按纵深排序，画在同 y 的角色前面。
## opts.ground = 贴地（画在角色下面）；opts.args 替换图片路径里的 %d%d（原版程序按武器 / 子弹种类拼图片名，如 shooteffect/pistol%d%d → pistol04）。
func _on_fx(path: String, at: Vector3, face: int, opts: Dictionary) -> void:
	var d := AniLib.load_raw(path)
	if d.is_empty():
		return
	var args := String(opts.get("args", ""))
	if args != "":
		d = d.duplicate()
		var frames: Array = []
		for f in d.get("frames", []):
			var nf: Dictionary = f.duplicate()
			var im = nf.get("img")
			if im is Array and String(im[0]).contains("%d%d"):
				nf["img"] = [String(im[0]).replace("%d%d", args), im[1]]
			frames.append(nf)
		d["frames"] = frames
	var e := AniView.new()
	e.autoplay = true
	e.free_on_end = true
	e.facing = face
	e.position = Vector2(at.x, at.y - at.z)
	# ground = 贴地特效（魔法阵等），和毒池一样画在所有角色下面
	e.z_index = Z_BOTTOM + 10 if opts.get("ground", false) else clampi(int(at.y) * 2 + 3, -4000, 4000)
	e.play_data(d, 0)
	_actors.add_child(e)


## 影子：脚底椭圆（估；原版是把人物图压扁斜切成影子，后续再做）。
func _draw_shadows() -> void:
	for c in world.chars:
		var k := clampf(1.0 - c.pos.z / 400.0, 0.4, 1.0)
		_shadow.draw_set_transform(Vector2(c.pos.x, c.pos.y), 0.0, Vector2(1.0, 0.3))
		_shadow.draw_circle(Vector2.ZERO, 24.0 * k, Color(0, 0, 0, 0.35 * k))
	_shadow.draw_set_transform(Vector2.ZERO)


func _draw_boxes() -> void:
	if not show_boxes:
		return
	var ents: Array = world.chars + world.objects
	for m in world.map_objs:
		ents.append(m)
		ents.append_array(m.parts)
	for e in ents:
		if e is DnfCharacter:
			for b in e.world_dmg_boxes():
				_overlay.draw_rect(DnfBox.screen_rect(b), Color(0.3, 0.6, 1, 0.9), false, 1.0)
		for b in e.world_atk_boxes():
			_overlay.draw_rect(DnfBox.screen_rect(b), Color(1, 0.2, 0.2, 0.9), false, 2.0)
		_overlay.draw_circle(Vector2(e.pos.x, e.pos.y), 2.0, Color(1, 1, 0, 0.8))
