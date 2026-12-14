class_name ScreenFx
extends Node2D
## 全屏特效层（屏幕坐标，原版 800×600）：只影响画面，不读写任何逻辑 / 联机同步状态。由 WorldView 创建，每帧抵消镜头偏移。
## 两种来源：
##   1) 角色标记 DnfCharacter.screen_dim：key → {"color": [r,g,b]（0~255，缺省黑）, "alpha": 0~1, "fade_in_ms", "fade_out_ms"}
##      持续的全屏遮罩（暗天波动眼领域期间画面变暗）。画在地图之上、角色与贴地特效之下（原版 bottomlayer）。
##      多个标记取最暗的那个；标记撤销后按 fade_out_ms 淡出（0 = 立刻消失）。
##   2) 内核信号 DnfWorld.screen_fx(path, at, opts)：在屏幕坐标 at 播放一次 ani。opts：
##      layer     "back" = 地图之上、角色之下（遮罩之上）；缺省 "front" = 盖在所有角色 / 特效之上、伤害数字与 HUD 之下
##      delay_ms  延后出现；life_ms 存在时间（到时删除；缺省 = ani 播完即删）。给了 life_ms 时不循环的 ani 播完停在最后一帧直到到时
##      scale     整体缩放；facing -1 = 左右镜像
##      vel       初速度 Vector2（px/s）；gravity 向下加速度（px/s²）；spin 旋转角速度（弧度/s）
##      fade      [起始不透明度, 结束不透明度]（按 life_ms 线性过渡）
##      burst     粒子：{"anis": [路径…], "count", "area": [宽, 高], "speed": [最小, 最大], "gravity", "life_ms",
##                "fade": [a0, a1], "spin": 最大角速度, "delay_ms": 每个粒子在 0~该值内随机延后}
##                在 at 周围 area 内随机生成 count 个，向随机方向飞出（随机数只用于画面，不用 world.rng）。

const Z_DIM := -3596        # MapView.Z_BOTTOM(-3600) 之上、贴地特效（WorldView.Z_BOTTOM + 8 / +10）之下
const Z_BACK := -3594
const Z_FRONT := 4070       # 地图 close 层（4050）之上、伤害数字（battle fx 4090）之下
const SCREEN := Vector2(800, 600)

var world: DnfWorld
var _dim: Node2D
var _dim_a := 0.0
var _dim_col := Color.BLACK
var _dim_out_ms := 0.0
var _dim_peak := 0.0
var _items: Array = []      # {view, pos, vel, gravity, spin, life, t, delay, fade}


func _init(w: DnfWorld = null) -> void:
	world = w
	_dim = Node2D.new()
	_dim.z_index = Z_DIM
	_dim.draw.connect(_draw_dim)
	add_child(_dim)
	if w != null:
		w.screen_fx.connect(_on_screen_fx)


func _process(delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	var p := get_parent()
	position = -(p as Node2D).position if p is Node2D else Vector2.ZERO   # WorldView 跟随镜头；这里抵消回屏幕坐标
	_update_dim(delta * 1000.0)
	_update_items(delta)


# ------------------------------------------------------------------ 全屏遮罩
func _update_dim(dt: float) -> void:
	var target := 0.0
	var fade_in := 1.0
	for c in world.chars:
		var sd = c.get("screen_dim")
		if not sd is Dictionary:
			continue
		for spec in sd.values():
			var a := float(spec.get("alpha", 0.5))
			if a > target:
				target = a
				fade_in = float(spec.get("fade_in_ms", 0.0))
				_dim_out_ms = float(spec.get("fade_out_ms", 0.0))
				var col: Array = spec.get("color", [0, 0, 0])
				_dim_col = Color8(int(col[0]), int(col[1]), int(col[2]))
	var before := _dim_a
	if target > _dim_a:
		_dim_peak = target
		_dim_a = target if fade_in <= 0.0 else minf(target, _dim_a + target * dt / fade_in)
	elif target < _dim_a:
		_dim_a = target if _dim_out_ms <= 0.0 else maxf(target, _dim_a - maxf(_dim_peak, 0.01) * dt / _dim_out_ms)
	if before != _dim_a:
		_dim.queue_redraw()


func _draw_dim() -> void:
	if _dim_a <= 0.0:
		return
	var size := get_viewport_rect().size if is_inside_tree() else SCREEN
	var c := _dim_col
	c.a = _dim_a
	_dim.draw_rect(Rect2(Vector2(-16, -16), Vector2(maxf(size.x, SCREEN.x), maxf(size.y, SCREEN.y)) + Vector2(32, 32)), c)   # 多盖一圈，震屏时边缘不露


# ------------------------------------------------------------------ 一次性全屏特效
func _on_screen_fx(path: String, at: Vector2, opts: Dictionary) -> void:
	var b = opts.get("burst")
	if b is Dictionary:
		_burst(path, at, b, opts)
		return
	_spawn(path, at, opts)


func _burst(path: String, at: Vector2, b: Dictionary, opts: Dictionary) -> void:
	var anis: Array = b.get("anis", [])
	if anis.is_empty() and path != "":
		anis = [path]
	if anis.is_empty():
		return
	var area: Array = b.get("area", [0, 0])
	var sp: Array = b.get("speed", [0, 0])
	var spin := float(b.get("spin", 0.0))
	for i in int(b.get("count", 1)):
		var p := at + Vector2(randf_range(-0.5, 0.5) * float(area[0]), randf_range(-0.5, 0.5) * float(area[1]))
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var o := opts.duplicate()
		o.erase("burst")
		o["vel"] = dir * randf_range(float(sp[0]), float(sp[1]))
		o["gravity"] = float(b.get("gravity", 0.0))
		o["life_ms"] = float(b.get("life_ms", 700.0))
		o["spin"] = randf_range(-spin, spin)
		o["delay_ms"] = float(opts.get("delay_ms", 0.0)) + randf() * float(b.get("delay_ms", 0.0))
		if b.has("fade"):
			o["fade"] = b["fade"]
		if randf() < 0.5:
			o["facing"] = -1
		_spawn(String(anis[randi() % anis.size()]), p, o)


func _spawn(path: String, at: Vector2, opts: Dictionary) -> void:
	var d := AniLib.load_raw(path)
	if d.is_empty():
		return
	var v := AniView.new()
	v.autoplay = false
	v.facing = int(opts.get("facing", 1))
	if opts.has("scale"):
		v.draw_scale = Vector2.ONE * float(opts["scale"])
	var life := float(opts.get("life_ms", -1.0))
	v.free_on_end = false
	v.play_data(d, -1 if life > 0.0 else 0)
	v.position = at
	v.z_index = Z_BACK if String(opts.get("layer", "front")) == "back" else Z_FRONT
	var delay := float(opts.get("delay_ms", 0.0))
	v.visible = delay <= 0.0
	v.autoplay = delay <= 0.0
	add_child(v)
	_items.append({"view": v, "pos": at, "vel": opts.get("vel", Vector2.ZERO), "gravity": float(opts.get("gravity", 0.0)),
		"spin": float(opts.get("spin", 0.0)), "life": life, "t": 0.0, "delay": delay, "fade": opts.get("fade", [])})


func _update_items(dt: float) -> void:
	var keep: Array = []
	for it in _items:
		var v: AniView = it["view"]
		if not is_instance_valid(v):
			continue
		if it["delay"] > 0.0:
			it["delay"] -= dt * 1000.0
			if it["delay"] > 0.0:
				keep.append(it)
				continue
			v.visible = true
			v.autoplay = true
		it["t"] += dt * 1000.0
		var life: float = it["life"]
		if (life > 0.0 and it["t"] >= life) or (life <= 0.0 and v.ani != null and v.ani.finished):
			v.queue_free()
			continue
		it["vel"] += Vector2(0, it["gravity"] * dt)
		it["pos"] += it["vel"] * dt
		v.position = it["pos"]
		v.rotation += it["spin"] * dt
		var fd: Array = it["fade"]
		if fd.size() == 2 and life > 0.0:
			v.modulate.a = lerpf(float(fd[0]), float(fd[1]), clampf(it["t"] / life, 0.0, 1.0))
		keep.append(it)
	_items = keep
