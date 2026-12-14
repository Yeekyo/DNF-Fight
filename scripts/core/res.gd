extends Node
## 原版资源（DNF-Fight/assets_gen/，由 tools/build_assets.py 生成）的定位与运行时加载。
## 不走 Godot 导入：图片（无损 WebP，少数 PNG）用 Image.load_from_file，OGG 用 AudioStreamOggVorbis.load_from_file，全部带缓存。
##
## 资源根目录查找顺序：设置里的自定义目录 → .app/Contents/Resources/assets_gen（macOS）→ exe 同目录 assets_gen（Windows）→ 编辑器下的 res://assets_gen。
## 图集：img/<IMG 路径>.webp（或 .png）+ .json，json.frames[i] = [ax, ay, w, h, ox, oy]
##   (ax, ay, w, h) 图集中的区域，(ox, oy) 该帧在 IMG 画布中的偏移。

var root := ""
var _json := {}
var _atlas := {}      # IMG 路径 → {"tex": Texture2D, "frames": Array}；加载失败为 null
var _ogg := {}
var _sound_map: Dictionary = {}


func _ready() -> void:
	root = find_root()
	if root == "":
		push_error("Res: 找不到 assets_gen 资源目录，请先运行 tools/build_assets.py 或在设置中指定目录")
	else:
		var m = json("sound_map.json")
		_sound_map = m if m is Dictionary else {}


func find_root() -> String:
	var cands: Array[String] = []
	var env := OS.get_environment("DNF_ASSETS_DIR")   # 打包脚本自检用（export_win.sh 在 Mac 上加载 Windows 版 pck）
	if env != "":
		cands.append(env)
	var custom: String = Settings.get("assets_dir") if Settings.get("assets_dir") != null else ""
	if custom != "":
		cands.append(custom)
	var exe_dir := OS.get_executable_path().get_base_dir()
	# 导出的 .app：<名称>.app/Contents/MacOS/<可执行文件> → Contents/Resources/assets_gen
	cands.append(exe_dir.path_join("../Resources/assets_gen").simplify_path())
	# 导出的 Windows 版：<名称>.exe 同目录下的 assets_gen（export_win.sh）
	cands.append(exe_dir.path_join("assets_gen"))
	# 单文件 Windows 版：assets_gen 合并进 exe 内嵌的 pck
	cands.append("res://assets_gen")
	cands.append(ProjectSettings.globalize_path("res://assets_gen"))
	for c in cands:
		if DirAccess.dir_exists_absolute(c) and FileAccess.file_exists(c.path_join("manifest.json")):
			return c
	return ""


func path(rel: String) -> String:
	return root.path_join(rel)


func exists(rel: String) -> bool:
	return root != "" and FileAccess.file_exists(path(rel))


func json(rel: String) -> Variant:
	if _json.has(rel):
		return _json[rel]
	var v: Variant = null
	if exists(rel):
		v = JSON.parse_string(FileAccess.get_file_as_string(path(rel)))
	_json[rel] = v
	return v


## PVF 脚本的 JSON（rel 为 pvf 内路径，如 "map/bwanga/bwanga_pvp.map"）。
func pvf(rel: String) -> Variant:
	return json("pvf/%s.json" % rel.to_lower())


## IMG 图集。img 为 IMG 路径（不带扩展名，如 "character/swordman/equipment/avatar/skin/sm_body0000"）。
func atlas(img: String) -> Variant:
	img = img.to_lower()
	if _atlas.has(img):
		return _atlas[img]
	var a: Variant = null
	# 图片优先无损 WebP（tools/shrink.py to_webp，逐像素与原 PNG 一致），没有再用 PNG（转出来不更小的少数图保留 PNG）
	var file := path("img/%s.webp" % img)
	if not FileAccess.file_exists(file):
		file = path("img/%s.png" % img)
	var meta = json("img/%s.json" % img)
	if meta is Dictionary and FileAccess.file_exists(file):
		var im := Image.load_from_file(file)
		if im != null:
			a = {"tex": ImageTexture.create_from_image(im), "frames": meta.get("frames", [])}
	_atlas[img] = a
	return a


## 取 IMG 的第 idx 帧：{"tex", "region": Rect2, "offset": Vector2}；没有该帧返回空字典。
func frame(img: String, idx: int) -> Dictionary:
	var a = atlas(img)
	if a == null or idx < 0 or idx >= a["frames"].size():
		return {}
	var f: Array = a["frames"][idx]
	return {"tex": a["tex"], "region": Rect2(f[0], f[1], f[2], f[3]), "offset": Vector2(f[4], f[5])}


func ogg(rel: String) -> AudioStream:
	if _ogg.has(rel):
		return _ogg[rel]
	var st: AudioStream = null
	if exists(rel):
		st = AudioStreamOggVorbis.load_from_file(path(rel))
	_ogg[rel] = st
	return st


## 原版音效 ID（ani 帧上的 sound 字段，如 "SM_JUMP"）→ AudioStream。
func sound(id: String) -> AudioStream:
	var e = _resolve_sound(id, 0)
	var st: AudioStream = null
	if e is Dictionary and e.has("file"):
		st = ogg("sound/" + e["file"])
	elif e is Dictionary and e.has("music"):
		st = ogg("music/" + e["music"])
	_trace_sound(id, _sound_map.get(id), st)
	return st


## 原版 <RANDOM>（{"random": [[ID, 权重], ...]}，按权重随机挑一个）/ <GROUP>（{"group": [[ID, 1], ...]}，
## 原版按 DELAY 延迟播放，这里取第一个立即播，估）递归解析到具体文件条目。只影响听感，用全局随机，不进战斗逻辑。
func _resolve_sound(id: String, depth: int):
	var e = _sound_map.get(id)
	if depth > 4 or not e is Dictionary:
		return e
	if e.has("random"):
		var items: Array = e["random"]
		var total := 0.0
		for it in items:
			total += float(it[1])
		var r := randf() * total
		for it in items:
			r -= float(it[1])
			if r <= 0.0:
				return _resolve_sound(String(it[0]), depth + 1)
		return _resolve_sound(String(items[-1][0]), depth + 1) if not items.is_empty() else null
	if e.has("group"):
		var g: Array = e["group"]
		return _resolve_sound(String(g[0][0]), depth + 1) if not g.is_empty() else null
	return e


## 测试用：环境变量 DNF_SOUND_TRACE=<文件> 时记录每次请求的音效 ID（id、文件、是否找到），用于核对哪些音效真的会播放。
var _trace_path := OS.get_environment("DNF_SOUND_TRACE")
var _traced := {}


func _trace_sound(id: String, e, st: AudioStream) -> void:
	if _trace_path == "" or _traced.has(id):
		return
	_traced[id] = true
	var f := FileAccess.open(_trace_path, FileAccess.READ_WRITE if FileAccess.file_exists(_trace_path) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	var file := String(e.get("file", e.get("music", ""))) if e is Dictionary else ""
	f.store_line("%s\t%s\t%s" % [id, file, "ok" if st != null else ("missing_file" if file != "" else "no_id")])


## 背景音乐：文件名（"pvp_bwanga"）或音效 ID（"M_PVP_BWANGA"）。
func music(name: String) -> AudioStream:
	var e = _sound_map.get(name)
	if e is Dictionary and e.has("music"):
		return ogg("music/" + e["music"])
	return ogg("music/%s.ogg" % name.to_lower())


## 对局结束时释放图集缓存（音效和 JSON 体积小，保留）。
func clear_images() -> void:
	_atlas.clear()
