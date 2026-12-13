class_name BuffFx
extends RefCounted
## 持续类技能特效的渲染（护盾、人偶光环、降防烟雾、属性徽章……）。只读内核标记：
##   source.buff_fx  key → {"start": [e…], "loop": [e…], "end": [e…]}（DnfCharacter / DnfPassiveObject）
##   source.fx_events [{id, e}]：一次性特效，按 id 增量播放
## e = {"ani", "back", "ground", "dy", "dx", "args"}：
##   back   画在本体后面（AniView 的身后容器）；ground 贴地（放到世界层 fx_parent，画在所有角色下面，每帧跟随位置）；
##   dy/dx  相对脚底点抬高 / 前移（px，随朝向镜像）；args 替换图片路径里的 %d%d。
## start 播完一遍后才开始 loop；key 撤销时停掉 loop、播 end。特效 ani 的 IMAGE_RATE / ROTATE 由 AniLayer 按原版规则处理。

var host: AniView
var _back: Node2D
var _front: Node2D
var _active := {}        # key → {"spec", "t", "start_ms", "looped", "views": [AniView]}
var _ground: Array = []  # [{"v": AniView, "e": e}]
var _last_id := 0


func _init(h: AniView) -> void:
	host = h
	_back = Node2D.new()
	_front = Node2D.new()
	host.add_child(_back)
	host.move_child(_back, 0)   # 身后：排在本体图层之前
	host.add_child(_front)
	host.tree_exiting.connect(_clear_ground)


func update(src, delta: float) -> void:
	var bf: Dictionary = src.get("buff_fx")
	for key in _active.keys():
		if not bf.has(key) or bf[key] != _active[key]["spec"]:
			_end(key)
	for key in bf:
		if not _active.has(key):
			_begin(key, bf[key])
	var dt := delta * 1000.0
	for key in _active:
		var a: Dictionary = _active[key]
		a["t"] += dt
		if not a["looped"] and a["t"] >= a["start_ms"]:
			a["looped"] = true
			for e in a["spec"].get("loop", []):
				var v := _spawn(e, true)
				if v != null:
					a["views"].append(v)
	for ev in src.get("fx_events"):
		if int(ev["id"]) > _last_id:
			_last_id = int(ev["id"])
			_spawn(ev["e"], false)
	_follow_ground(src)


func _begin(key: String, spec: Dictionary) -> void:
	var start_ms := 0.0
	for e in spec.get("start", []):
		var v := _spawn(e, false)
		if v != null and v.ani != null:
			start_ms = maxf(start_ms, v.ani.total_ms())
	_active[key] = {"spec": spec, "t": 0.0, "start_ms": start_ms, "looped": false, "views": []}


func _end(key: String) -> void:
	var a: Dictionary = _active[key]
	for v in a["views"]:
		if is_instance_valid(v):
			v.queue_free()
	for e in a["spec"].get("end", []):
		_spawn(e, false)
	_active.erase(key)


func _spawn(e: Dictionary, loop: bool) -> AniView:
	var d := AniLib.load_raw(String(e.get("ani", "")))
	if d.is_empty():
		return null
	if e.get("no_als", false) and d.has("als"):   # 只要主动画（例如只镜像半张图的主体，附加图层本身完整、不需要再画一份）
		d = d.duplicate()
		d.erase("als")
	var args := String(e.get("args", ""))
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
	var v := AniView.new()
	if e.get("mirror", false):   # 左右镜像（原版只给半张图、另一半由程序镜像补上的特效，如魔狱血刹血柱 kaaa-d2）
		v.facing = -1
	v.autoplay = true
	v.free_on_end = not loop
	v.play_data(d, 1 if loop else 0)
	if e.get("ground", false) and host.fx_parent != null:
		v.z_index = WorldView.Z_BOTTOM + 8
		host.fx_parent.add_child(v)
		_ground.append({"v": v, "e": e})
	else:
		v.position = Vector2(float(e.get("dx", 0.0)), -float(e.get("dy", 0.0)))
		(_back if e.get("back", false) else _front).add_child(v)
	return v


## 贴地特效：放在世界层，按本体的地面位置（不含高度）和朝向每帧跟随。
func _follow_ground(src) -> void:
	var keep: Array = []
	for g in _ground:
		if not is_instance_valid(g["v"]):   # 一次性的贴地特效播完已自行释放
			continue
		var v: AniView = g["v"]
		var f := int(src.get("facing")) if src.get("facing") != null else 1
		v.facing = f
		v.position = Vector2(src.pos.x + float(g["e"].get("dx", 0.0)) * f, src.pos.y - float(g["e"].get("dy", 0.0)))
		keep.append(g)
	_ground = keep


func _clear_ground() -> void:
	for g in _ground:
		if is_instance_valid(g["v"]):
			g["v"].queue_free()
	_ground.clear()
