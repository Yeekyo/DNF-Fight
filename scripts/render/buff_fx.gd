class_name BuffFx
extends RefCounted
## 持续类技能特效的渲染（护盾、人偶光环、降防烟雾、属性徽章……）。只读内核标记：
##   source.buff_fx  key → {"start": [e…], "loop": [e…], "end": [e…]}（DnfCharacter / DnfPassiveObject）
##   source.fx_events [{id, e}]：一次性特效，按 id 增量播放
## e = {"ani", "back", "ground", "dy", "dx", "args"}：
##   back   画在本体后面（AniView 的身后容器）；ground 贴地（放到世界层 fx_parent，画在所有角色下面，每帧跟随位置）；
##   dy/dx  相对脚底点抬高 / 前移（px，随朝向镜像）；args 替换图片路径里的 %d%d / %02d。
##   hold   （start 条目）播一遍后停在最后一帧常驻，key 撤销时一起清掉（魔狱血刹飞入后悬浮的魔剑）；scale 整体缩放；
##   vflip  以脚底为轴上下翻转（原版只给四分之一的地面圈，如极·鬼剑术剑阵 floor_circle，四向镜像补齐）；
##   rgba   [r,g,b,a] 覆盖所有帧的 RGBA（原版程序另行着色 / 保持颜色时用）；
##   sync   （start 条目）不自己推进，逐帧跟随本体当前帧号（物件主动画被脚本停在保持帧 / set_frame 跳帧时叠加层同步，如属性轰炸结晶下落）。
## start 播完一遍后才开始 loop；key 撤销时停掉 loop、播 end。特效 ani 的 IMAGE_RATE / ROTATE 由 AniLayer 按原版规则处理。

var host: AniView
var _back: Node2D
var _front: Node2D
var _active := {}        # key → {"spec", "t", "start_ms", "looped", "views": [AniView]}
var _ground: Array = []  # [{"v": AniView, "e": e}]
var _sync: Array = []    # sync 条目的 AniView：逐帧跟随本体帧号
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
	_follow_sync(src)
	for ev in src.get("fx_events"):
		if int(ev["id"]) > _last_id:
			_last_id = int(ev["id"])
			_spawn(ev["e"], false)
	_follow_ground(src)


func _begin(key: String, spec: Dictionary) -> void:
	var start_ms := 0.0
	var views: Array = []
	for e in spec.get("start", []):
		var v := _spawn(e, false)
		if v != null and (e.get("hold", false) or e.get("sync", false)):
			views.append(v)
		elif v != null and v.ani != null:
			start_ms = maxf(start_ms, v.ani.total_ms())
	_active[key] = {"spec": spec, "t": 0.0, "start_ms": start_ms, "looped": false, "views": views}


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
	if args != "":   # 图片路径模板 %d%d / %02d（原版由程序填编号）
		d = AniLib.with_args(d, args)
	if e.get("rgba") is Array:   # 所有帧的 RGBA 换成固定值（原版程序保持的颜色与 ani 末帧不同时用，如暗天波动眼领域暗圈）
		d = _with_rgba(d, e["rgba"])
	var v := AniView.new()
	if e.get("mirror", false):   # 左右镜像（原版只给半张图、另一半由程序镜像补上的特效，如魔狱血刹血柱 kaaa-d2）
		v.facing = -1
	v.autoplay = not e.get("sync", false)
	v.free_on_end = not loop and not e.get("hold", false) and not e.get("sync", false)
	v.play_data(d, 1 if loop else 0)
	if e.get("sync", false):
		_sync.append(v)
	# 缩放 / 上下翻转写进 draw_scale：AniView.refresh 每帧按 facing × draw_scale 重设 scale，直接改 scale 会被覆盖
	if e.has("scale"):
		v.draw_scale = Vector2.ONE * float(e["scale"])
	if e.get("vflip", false):
		v.draw_scale.y = -v.draw_scale.y
	v.refresh()
	if e.get("ground", false) and host.fx_parent != null:
		v.z_index = WorldView.Z_BOTTOM + 8
		host.fx_parent.add_child(v)
		_ground.append({"v": v, "e": e})
	else:
		v.position = Vector2(float(e.get("dx", 0.0)), -float(e.get("dy", 0.0)))
		(_back if e.get("back", false) else _front).add_child(v)
	return v


static func _with_rgba(d: Dictionary, rgba: Array) -> Dictionary:
	var out := d.duplicate()
	var frames: Array = []
	for f in d.get("frames", []):
		var nf: Dictionary = f.duplicate()
		nf["rgba"] = rgba
		frames.append(nf)
	out["frames"] = frames
	return out


## 贴地特效：放在世界层，按本体的地面位置（不含高度）和朝向每帧跟随。
func _follow_ground(src) -> void:
	var keep: Array = []
	for g in _ground:
		if not is_instance_valid(g["v"]):   # 一次性的贴地特效播完已自行释放
			continue
		var v: AniView = g["v"]
		var f := int(src.get("facing")) if src.get("facing") != null else 1
		v.facing = -f if g["e"].get("mirror", false) else f   # 贴地层同样支持左右镜像
		v.position = Vector2(src.pos.x + float(g["e"].get("dx", 0.0)) * f, src.pos.y - float(g["e"].get("dy", 0.0)))
		keep.append(g)
	_ground = keep


## sync 条目：帧号跟随本体（本体被脚本停在保持帧或跳帧时叠加层不错位）。
func _follow_sync(src) -> void:
	var a = src.get("ani")
	if _sync.is_empty() or a == null or not a.is_valid():
		return
	var keep: Array = []
	for v in _sync:
		if not is_instance_valid(v) or v.ani == null:
			continue
		var i: int = mini(a.index, v.ani.frame_count() - 1)
		if v.ani.index != i:
			v.ani.set_frame(i)
			v.refresh()
		keep.append(v)
	_sync = keep


func _clear_ground() -> void:
	for g in _ground:
		if is_instance_valid(g["v"]):
			g["v"].queue_free()
	_ground.clear()
