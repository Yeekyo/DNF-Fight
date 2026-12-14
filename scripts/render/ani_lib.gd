class_name AniLib
## 渲染用的 ani 数据工具。
## 两种来源统一成同一种帧格式 {"delay", "pos", "img": [IMG 路径, 帧号], "fx", "rgba", "rate", "rot", ...}：
##   1) 职业数据 dnf/<cid>/data/ani/*.json（build_reference.py 已解析好 img）；
##   2) 原始 PVF ani（assets_gen/pvf/**.ani.json，技能特效、als 附加图层），img 为 [图号, 帧号]，这里换成路径。
## 身体动作的 IMG 路径带模板（"…/sm_body%04d"），表示按纸娃娃各图层的同一帧号绘制。

static var _raw := {}


## 读取原始 PVF ani（pvf 内路径，大小写不敏感，可带 "../"），返回统一格式；不存在返回 {}。
static func load_raw(pvf_path: String) -> Dictionary:
	var key := pvf_path.to_lower().simplify_path()
	if _raw.has(key):
		return _raw[key]
	var out := {}
	var d = Res.pvf(key)
	if d is Dictionary and d.has("frames"):
		out = normalize_raw(d, key)
		var als = Res.pvf(key + ".als")
		if als is Dictionary and not als.get("sections", []).is_empty():
			out["als"] = als["sections"]
	_raw[key] = out
	return out


static func normalize_raw(d: Dictionary, src := "") -> Dictionary:
	var images: Array = []
	for p in d.get("images", []):
		images.append(img_path(String(p)))
	var frames: Array = []
	for f in d["frames"]:
		var nf: Dictionary = f.duplicate()
		var im = f.get("img")
		if im is Array and im.size() == 2 and int(im[0]) >= 0 and int(im[0]) < images.size():
			nf["img"] = [images[int(im[0])], int(im[1])]
		else:
			nf.erase("img")
		frames.append(nf)
	var out := {"src": src, "loop": d.get("loop", 0), "frames": frames}
	if d.has("als"):
		out["als"] = d["als"]
	return out


## PVF 里的 IMG 引用（"Character/Swordman/Effect/x.img"）→ 资源路径（小写、无扩展名）。
static func img_path(p: String) -> String:
	p = p.replace("\\", "/").to_lower()
	if p.ends_with(".img"):
		p = p.substr(0, p.length() - 4)
	return p


## als 中 [use animation] 的相对路径 → pvf 内路径（相对于 ani 自身所在目录）。
static func resolve(src: String, rel: String) -> String:
	return src.get_base_dir().path_join(rel.replace("\\", "/")).simplify_path().to_lower()


## 解析 ani 的 als 附加图层：
##   [use animation] 路径 名字          声明
##   [add] / [none effect add] 起始帧 深度 名字   随主体播放的图层（深度 < 0 在身体后，≥ 0 在身体前）
##   [create draw only object] 起始帧 名字 ? 层次 ?   脱离角色、留在原地播放完的特效（层次 -1 在身体后，1/2 在前）
##   [remove] 帧 深度 名字                在该帧移除图层
## 返回 [{"kind": "layer"|"object"|"remove", "frame", "depth", "name", "ani": Dictionary}]
static func als_entries(ani_data: Dictionary) -> Array:
	var als: Array = ani_data.get("als", [])
	if als.is_empty():
		return []
	var src: String = ani_data.get("src", "")
	var decl := {}
	var out: Array = []
	for e in als:
		var tag: String = e[0]
		var v: Array = e[1]
		match tag:
			"[use animation]":
				if v.size() >= 2:
					decl[String(v[1])] = load_raw(resolve(src, String(v[0])))
			"[add]", "[none effect add]":
				out.append({"kind": "layer", "frame": int(v[0]), "depth": int(v[1]), "name": String(v[2])})
			"[create draw only object]":
				out.append({"kind": "object", "frame": int(v[0]), "depth": int(v[3]) if v.size() > 3 else 1, "name": String(v[1])})
			"[remove]":
				out.append({"kind": "remove", "frame": int(v[0]), "depth": int(v[1]), "name": String(v[2])})
	for o in out:
		o["ani"] = decl.get(o["name"], {})
	return out


## 技能特效（data/skill_fx.json，tools/build_skill_fx.py 生成）：原版很多技能的刀光 / 冲击波不在 ani / als 里，
## 由程序在放技能时叠加 character/<职业>/effect/animation/… 的特效 ani。这里按身体动作（src，忽略 .[pvp]）查表，
## 返回和 als_entries 同格式的条目，额外带 "skip"：图层从主体第 frame 帧开始，特效自身时间从 skip 毫秒起算。
## 条目带 "skill" 时只在该技能使用这个动作时出现（例如上挑借用第 3 段普攻 attack3）。
## 条目带 "body" 时算作身体图层（例如血之狂暴二刀流手里的第二把剑），和身体一起受角色效果层影响。
static var _fx_map = null


static func skill_fx_entries(ani_data: Dictionary, skill_key := "") -> Array:
	if _fx_map == null:
		var f := FileAccess.open("res://data/skill_fx.json", FileAccess.READ)
		var d = JSON.parse_string(f.get_as_text()) if f != null else null
		_fx_map = d.get("anis", {}) if d is Dictionary else {}
	var key := String(ani_data.get("src", "")).to_lower().replace(".[pvp]", "")
	var out: Array = []
	for e in _fx_map.get(key, []):
		if e.has("skill"):   # 技能过滤：单个 key 或 key 列表（同一身体动作被多个技能复用时）
			var sk = e["skill"]
			if (sk is Array and not sk.has(skill_key)) or (not sk is Array and String(sk) != skill_key):
				continue
		var la := load_raw(String(e["ani"]))
		if la.is_empty():
			continue
		if e.has("args"):
			la = with_args(la, String(e["args"]))
		out.append({"kind": "object" if e.get("obj", false) else "layer", "frame": int(e.get("frame", 0)),
			"depth": int(e.get("depth", 1)), "name": String(e["ani"]), "skip": float(e.get("skip", 0)), "ani": la,
			"skill_fx": true, "body": bool(e.get("body", false))})
	return out


## 图片路径模板（%02d / %d%d，原版由程序填编号）替换成 args 的副本，例如极·鬼剑术 weapon00%02d → weapon0001。按 (动画, args) 缓存。
static var _args_cache := {}


static func with_args(la: Dictionary, args: String) -> Dictionary:
	var ck := String(la.get("src", "")) + "|" + args
	if _args_cache.has(ck):
		return _args_cache[ck]
	var d := la.duplicate()
	var frames: Array = []
	for f in la.get("frames", []):
		var nf: Dictionary = f.duplicate()
		var im = nf.get("img")
		if im is Array:
			nf["img"] = [String(im[0]).replace("%02d", args).replace("%d%d", args), im[1]]
		frames.append(nf)
	d["frames"] = frames
	_args_cache[ck] = d
	return d


## 帧起始时间表（毫秒）。
static func frame_starts(frames: Array) -> Array[float]:
	var out: Array[float] = []
	var t := 0.0
	for f in frames:
		out.append(t)
		t += maxf(1.0, float(f.get("delay", 0)))
	return out


## 某时刻（毫秒）对应的帧号；超出末尾时循环动画回绕，非循环返回 -1。
static func frame_at(frames: Array, t_ms: float, loop: bool) -> int:
	if frames.is_empty() or t_ms < 0.0:
		return -1
	var total := 0.0
	for f in frames:
		total += maxf(1.0, float(f.get("delay", 0)))
	if t_ms >= total:
		if not loop:
			return -1
		t_ms = fmod(t_ms, total)
	var acc := 0.0
	for i in frames.size():
		acc += maxf(1.0, float(frames[i].get("delay", 0)))
		if t_ms < acc:
			return i
	return frames.size() - 1


## 原版 [INTERPOLATION]：当前帧带 interp=1 时，位置 / IMAGE_RATE / IMAGE_ROTATE / RGBA 随帧内进度 u（0~1）向下一帧过渡。
## 返回用于绘制的帧（不带插值时原样返回）；缺省值：rate (1,1)、rot 0、rgba (255,255,255,255)。
static func interp_frame(frames: Array, i: int, u: float) -> Dictionary:
	if i < 0 or i >= frames.size():
		return {}
	var f: Dictionary = frames[i]
	if int(f.get("interp", 0)) != 1 or i + 1 >= frames.size():
		return f
	var n: Dictionary = frames[i + 1]
	u = clampf(u, 0.0, 1.0)
	var out := f.duplicate()
	var p0: Array = f.get("pos", [0, 0])
	var p1: Array = n.get("pos", p0)
	out["pos"] = [lerpf(float(p0[0]), float(p1[0]), u), lerpf(float(p0[1]), float(p1[1]), u)]
	var r0: Array = f.get("rate", [1.0, 1.0])
	var r1: Array = n.get("rate", [1.0, 1.0])
	if f.has("rate") or n.has("rate"):
		out["rate"] = [lerpf(float(r0[0]), float(r1[0]), u), lerpf(float(r0[1]), float(r1[1]), u)]
	if f.has("rot") or n.has("rot"):
		out["rot"] = lerpf(float(f.get("rot", 0.0)), float(n.get("rot", 0.0)), u)
	if f.has("rgba") or n.has("rgba"):
		var c0: Array = f.get("rgba", [255, 255, 255, 255])
		var c1: Array = n.get("rgba", [255, 255, 255, 255])
		out["rgba"] = [lerpf(c0[0], c1[0], u), lerpf(c0[1], c1[1], u), lerpf(c0[2], c1[2], u), lerpf(c0[3], c1[3], u)]
	return out


## frame_at 对应帧内的进度（0~1），用于插值。
static func frame_progress(frames: Array, t_ms: float, loop: bool, i: int) -> float:
	if i < 0 or frames.is_empty():
		return 0.0
	var total := 0.0
	for f in frames:
		total += maxf(1.0, float(f.get("delay", 0)))
	if loop and t_ms >= total:
		t_ms = fmod(t_ms, total)
	var acc := 0.0
	for k in i:
		acc += maxf(1.0, float(frames[k].get("delay", 0)))
	return (t_ms - acc) / maxf(1.0, float(frames[i].get("delay", 0)))
