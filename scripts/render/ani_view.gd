class_name AniView
extends Node2D
## 显示一个 ani：角色（纸娃娃各图层合成）、投射物 / 召唤物、独立特效都用它。
## - 帧 img 的路径带模板（"…/sm_body%04d"）时：按 appearance 的每个图层（皮肤、头发、上衣、武器……）取同一帧号叠加，
##   图层顺序按 z 升序（原版 [layer variation] 的深度）。否则直接画该 IMG。
## - als 附加图层：[add] 随主体时间同步播放（深度 < 0 在身体后），[create draw only object] 生成独立特效留在原地。
## - 技能特效（AniLib.skill_fx_entries）：原版程序叠加的刀光等，按同样的图层 / 独立特效规则播放。
## 只读逻辑对象（source 的 ani / pos / facing），不改任何逻辑状态。

var source = null              # DnfCharacter / DnfPassiveObject；为空时由外部设置 ani / facing / position
var ani: DnfAni
var facing := 1
var fx_parent: Node            # draw-only 特效挂在这里（世界层）；为空时挂到自己的父节点
var autoplay := false          # 独立特效：按真实时间推进 ani
var free_on_end := false
var speed := 1.0
var appearance: Array = []     # [{"img", "z"}]，z 升序
var draw_scale := Vector2.ONE  # 投射物“大小比率”
var offset_px := Vector2.ZERO  # 画面偏移（地图物件受击抖动）

var _back: Node2D
var _body: Node2D
var _front: Node2D
var _layers: Array[AniLayer] = []
var _single: AniLayer
var _mirror: AniLayer = null   # source.mirror_main 时，同一帧再左右镜像画一份（与主体同帧，不会错帧）
var _als: Array = []           # [{"e": entry, "node": AniLayer}]
var _objs: Array = []          # als 中的 draw-only 对象
var _removes: Array = []
var _starts: Array[float] = []
var _bound: DnfAni = null
var _last_idx := -1
var _status_fx: StatusFx = null
var _buff_fx: BuffFx = null      # 持续类技能特效（护盾、人偶光环……），source 有 buff_fx 标记时才建


func _init() -> void:
	_back = Node2D.new()
	_body = Node2D.new()
	_front = Node2D.new()
	add_child(_back)
	add_child(_body)
	add_child(_front)
	_single = AniLayer.new()
	_body.add_child(_single)


## 设置职业外观（assets_gen/classes/<cid>.json 的 appearance；缺图的图层自动跳过）。weapon = 武器类型（weapon_appearance 的键）。
func set_class(cid: String, weapon := "") -> void:
	for l in _layers:
		l.queue_free()
	_layers.clear()
	appearance.clear()
	var c = Res.json("classes/%s.json" % cid)
	if not c is Dictionary:
		return
	var ap: Array = c.get("appearance", []).duplicate()
	var wa: Dictionary = c.get("weapon_appearance", {})
	if weapon != "" and wa.has(weapon):   # 剑魂换武器：武器图层换成该类型的默认外观
		ap = ap.filter(func(a): return a.get("part", "") != "weapon") + wa[weapon]
	ap.sort_custom(func(a, b): return int(a["z"]) < int(b["z"]))
	for a in ap:
		var img: String = String(a["img"]).to_lower()
		if Res.atlas(img) == null:
			continue
		appearance.append({"img": img, "z": int(a["z"]), "part": a.get("part", "")})
		var l := AniLayer.new()
		_body.add_child(l)
		_layers.append(l)


## 独立播放一个 ani 数据（特效、查看器）。
func play_data(d: Dictionary, loop_override := -1) -> void:
	if loop_override >= 0:
		d = d.duplicate()
		d["loop"] = loop_override
	ani = DnfAni.new(d)
	refresh()


func _process(delta: float) -> void:
	if source != null:
		if not is_instance_valid(source) or (source.get("dead") == true and not (source.get("ghost_ms") is float and source.ghost_ms > 0.0)):
			queue_free()
			return
		ani = source.ani
		facing = source.facing
		position = Vector2(source.pos.x, source.pos.y - source.pos.z) + offset_px
		var st = source.get("status")
		modulate = Color.WHITE
		if st != null:
			_update_status(st, delta)
		var bf = source.get("buff_fx")
		if bf != null and (_buff_fx != null or not bf.is_empty() or not source.get("fx_events").is_empty()):
			if _buff_fx == null:
				_buff_fx = BuffFx.new(self)
			_buff_fx.update(source, delta)
		var al = source.get("alpha")
		if al != null:
			modulate.a = float(al)
		var ds = source.get("draw_scale")
		draw_scale = ds if ds is Vector2 else Vector2.ONE
	elif autoplay and ani != null:
		ani.advance(delta * 1000.0 * speed)
		if ani.finished and free_on_end:
			queue_free()
			return
	refresh()


## 异常状态：状态动画 / 粒子（StatusFx 子节点）+ 角色效果层（非叠加图层换成 StatusFx 的着色材质）。
func _update_status(st, delta: float) -> void:
	if _status_fx == null:
		var el = source.get("effect_layer")
		if st.effects.is_empty() and (el == null or el.is_empty()):
			return
		_status_fx = StatusFx.new()
		add_child(_status_fx)
	_status_fx.update(source, st, delta)
	var m: Material = _status_fx.mat if _status_fx.active else null
	_single.set_effect(m)
	for l in _layers:
		l.set_effect(m)
	for x in _als:   # 技能特效是原版程序另外生成的对象，不受角色效果层影响；标了 body 的（手里的武器）除外
		var fx_only: bool = x["e"].get("skill_fx", false) and not x["e"].get("body", false)
		x["node"].set_effect(null if fx_only else m)


func refresh() -> void:
	if ani != _bound:
		_bind(ani)
	scale = Vector2((-1.0 if facing < 0 else 1.0) * draw_scale.x, draw_scale.y)
	if ani == null or not ani.is_valid():
		_single.clear()
		for l in _layers:
			l.clear()
		return
	_draw_body(AniLib.interp_frame(ani.frames, ani.index, ani.t_ms / ani.delay_of(ani.index)) if not ani.finished else ani.frame())
	_update_als()


func _draw_body(fr: Dictionary) -> void:
	var im = fr.get("img")
	if not im is Array or im.size() < 2:
		if _mirror != null:
			_mirror.clear()
		_single.clear()
		for l in _layers:
			l.clear()
		return
	var tpl: String = String(im[0]).to_lower()
	var i := int(im[1])
	if tpl.contains("%") and not _layers.is_empty():
		_single.clear()
		for k in _layers.size():
			_layers[k].show_frame(appearance[k]["img"], i, fr)
	else:
		for l in _layers:
			l.clear()
		_single.show_frame(tpl, i, fr)
	_draw_mirror(tpl, i, fr)


## 原版半张图特效（魔狱血刹血柱 / 消失光柱等）：同一帧左右镜像再画一份，和主体严格同步。
func _draw_mirror(tpl: String, i: int, fr: Dictionary) -> void:
	var want: bool = source != null and is_instance_valid(source) and source.get("mirror_main") == true and not tpl.contains("%")
	if not want:
		if _mirror != null:
			_mirror.clear()
		return
	if _mirror == null:
		_mirror = AniLayer.new()
		_mirror.scale = Vector2(-1, 1)
		_body.add_child(_mirror)
	_mirror.show_frame(tpl, i, fr)


func _bind(a: DnfAni) -> void:
	_bound = a
	_last_idx = -1
	for x in _als:
		x["node"].queue_free()
	_als.clear()
	_objs.clear()
	_removes.clear()
	_starts = []
	if a == null:
		return
	_starts = AniLib.frame_starts(a.frames)
	var sk = source.get("cur_skill") if source != null and is_instance_valid(source) else null
	for e in AniLib.als_entries(a.data) + AniLib.skill_fx_entries(a.data, sk.key if sk != null else ""):
		match e["kind"]:
			"layer":
				if e["ani"].is_empty():
					continue
				var n := AniLayer.new()
				(_back if e["depth"] < 0 else _front).add_child(n)
				_als.append({"e": e, "node": n})
			"object":
				if not e["ani"].is_empty():
					_objs.append(e)
			"remove":
				_removes.append(e)
	# 同一容器内按深度排序
	for box in [_back, _front]:
		var kids: Array[Node] = (box as Node).get_children()
		kids.sort_custom(func(x, y): return _depth_of(x) < _depth_of(y))
		for k in kids.size():
			box.move_child(kids[k], k)


func _depth_of(n: Node) -> int:
	for x in _als:
		if x["node"] == n:
			return x["e"]["depth"]
	return 0


func _update_als() -> void:
	var idx := ani.index
	var t := ani.elapsed_ms()
	for x in _als:
		var e: Dictionary = x["e"]
		var node: AniLayer = x["node"]
		var st: float = _starts[e["frame"]] if e["frame"] < _starts.size() else 0.0
		var removed := false
		for r in _removes:
			if r["name"] == e["name"] and idx >= r["frame"]:
				removed = true
		var la: Dictionary = e["ani"]
		var fi := -1 if removed or idx < e["frame"] else AniLib.frame_at(la["frames"], t - st + float(e.get("skip", 0.0)), int(la.get("loop", 0)) != 0)
		if fi < 0:
			node.clear()
			continue
		var f: Dictionary = la["frames"][fi]
		if int(f.get("interp", 0)) == 1:
			var lt := t - st + float(e.get("skip", 0.0))
			f = AniLib.interp_frame(la["frames"], fi, AniLib.frame_progress(la["frames"], lt, int(la.get("loop", 0)) != 0, fi))
		var im = f.get("img")
		if im is Array:
			node.show_frame(String(im[0]), int(im[1]), f)
		else:
			node.clear()
	# draw-only 对象：主体进入起始帧时生成一次（循环回绕后重新计数）
	if idx < _last_idx:
		_last_idx = -1
	for e in _objs:
		if _last_idx < e["frame"] and e["frame"] <= idx:
			_spawn_object(e)
	_last_idx = idx


func _spawn_object(e: Dictionary) -> void:
	var parent: Node = fx_parent if fx_parent != null else get_parent()
	if parent == null:
		return
	var v := AniView.new()
	v.autoplay = true
	v.free_on_end = true
	v.speed = ani.speed
	v.facing = facing
	v.fx_parent = parent
	v.position = position
	v.z_index = z_index + (-1 if e["depth"] < 0 else 1)
	v.play_data(e["ani"], 0)
	if e.get("skip", 0.0) > 0.0:
		v.ani.advance(float(e["skip"]))
	parent.add_child(v)
