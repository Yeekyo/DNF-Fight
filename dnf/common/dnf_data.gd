class_name DnfData
## 读取 tools/build_reference.py 生成的 JSON（带缓存）。
## 路径约定（rel 不带扩展名）：
##   ani  "animation/tripleslash1"、"po/animation/momentaryslash/start"（passive object 的动画）
##   atk  "attackinfo/tripleslash1"、"po/attackinfo/momentaryslashwave"
##   obj  "po/momentaryslashwave"
## 不含 "/" 的简写会自动补 "animation/"、"attackinfo/"、"po/"。

static var _cache := {}


static func load_json(path: String):
	if _cache.has(path):
		return _cache[path]
	var v = null
	if FileAccess.file_exists(path):
		v = JSON.parse_string(FileAccess.get_file_as_string(path))
	else:
		push_warning("DnfData: missing %s" % path)
	_cache[path] = v
	return v


static func class_file(cid: String, sub: String) -> String:
	return "res://dnf/%s/data/%s" % [cid, sub]


static func character(cid: String) -> Dictionary:
	var d = load_json(class_file(cid, "character.json"))
	return d if d is Dictionary else {}


static func skills(cid: String) -> Dictionary:
	var d = load_json(class_file(cid, "skills.json"))
	return d if d is Dictionary else {}


static func pvp_rules() -> Dictionary:
	var d = load_json("res://dnf/common/data/pvp_rules.json")
	return d if d is Dictionary else {}


static func ani_rel(rel: String) -> String:
	return rel if rel.contains("/") else "animation/" + rel


static func atk_rel(rel: String) -> String:
	return rel if rel.contains("/") else "attackinfo/" + rel


static func obj_rel(rel: String) -> String:
	return rel if rel.contains("/") else "po/" + rel


static func has_ani(cid: String, rel: String) -> bool:
	return FileAccess.file_exists(class_file(cid, "ani/%s.json" % ani_rel(rel)))


## 有 .[pvp].ani 变体时优先用决斗场版本（与原版决斗场行为一致）。
static func ani(cid: String, rel: String, prefer_pvp := true) -> Dictionary:
	rel = ani_rel(rel)
	var d = load_json(class_file(cid, "ani/%s.json" % rel))
	if not d is Dictionary:
		return {}
	if prefer_pvp and d.get("pvp_variant"):
		var p = load_json(class_file(cid, "ani/%s.json" % d["pvp_variant"]))
		if p is Dictionary:
			return p
	return d


## 攻击信息：[pvp] 段覆盖通用段。
static func atk(cid: String, rel: String) -> Dictionary:
	rel = atk_rel(rel)
	var d = load_json(class_file(cid, "atk/%s.json" % rel))
	if not d is Dictionary:
		return {}
	var out: Dictionary = d.duplicate(true)
	if out.has("pvp"):
		for k in out["pvp"]:
			out[k] = out["pvp"][k]
		out.erase("pvp")
	return out


static func obj(cid: String, rel: String) -> Dictionary:
	var d = load_json(class_file(cid, "obj/%s.json" % obj_rel(rel)))
	return d if d is Dictionary else {}
