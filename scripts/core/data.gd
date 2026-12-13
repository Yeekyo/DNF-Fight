extends Node
## game 自己的配置（对局规则、AI 难度、职业列表、决斗场地图）+ 职业概要。
## 职业的战斗数据由 dnf/common/dnf_data.gd（DnfData）读取，这里只整理界面要用的信息。

var rules: Dictionary = {}
var levels: Dictionary = {}
var difficulty: Dictionary = {}
var tower: Dictionary = {}         # 死亡之塔规则（data/config/tower.json）；楼层 / APC 数据见 TowerRun.load_default
var tower_floor_apcs: Dictionary = {}   # 每层固定 APC（data/tower/floor_apcs.json）
var classes: Dictionary = {}      # cid → 概要（见 _class_info）
var class_order: Array = []      # 已实现的转职，按基础职业 → 转职排序（data/classes.json 的顺序）
## 基础职业与转职（原版国服“角色转职”界面 classchange_bt 的按钮序号：帧号 = 序号 × 4 + 状态 0 常态 / 1 悬停 / 2 选中 / 3 禁用）。
## cid 为空 = 该转职还没实现（选人界面显示禁用态，后续批次补齐）。
const JOBS := [
	{"name": "鬼剑士", "short": "鬼剑", "job": "swordman", "subs": [[0, "swordman_weaponmaster"], [1, "swordman_soulbender"], [2, "swordman_berserker"], [3, "swordman_asura"]]},
	{"name": "格斗家", "short": "格斗", "job": "fighter", "subs": [[4, "fighter_nenmaster"], [5, "fighter_striker"], [6, "fighter_streetfighter"], [7, "fighter_grappler"]]},
	{"name": "神枪手", "short": "枪手", "job": "gunner", "subs": [[8, "gunner_ranger"], [9, "gunner_launcher"], [10, "gunner_mechanic"], [11, "gunner_spitfire"]]},
	{"name": "魔法师", "short": "法师", "job": "mage", "subs": [[12, "mage_elementalist"], [13, "mage_summoner"], [14, "mage_battlemage"], [15, "mage_witch"]]},
	{"name": "圣职者", "short": "圣职", "job": "priest", "subs": [[16, "priest_crusader"], [17, "priest_infighter"], [18, "priest_exorcist"], [19, "priest_avenger"]]},
	## 暗夜使者（刺客 / 死灵术士）是后来加入的职业，不在本作还原范围，2026-12-13 移除；备份与恢复步骤见 backup/thief/README.md
]


## 转职所属基础职业在 JOBS 里的序号（找不到返回 0）。
func job_index_of(cid: String) -> int:
	for i in JOBS.size():
		for sb in JOBS[i]["subs"]:
			if sb[1] == cid:
				return i
	return 0


## classchange_bt 按钮序号（帧号 = 序号 × 4 + 状态）。
func bt_index_of(cid: String) -> int:
	for j in JOBS:
		for sb in j["subs"]:
			if sb[1] == cid:
				return int(sb[0])
	return 0
var maps: Array = []
var _tex_cache: Dictionary = {}


func _ready() -> void:
	load_all()


func load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("missing data file: " + path)
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v == null:
		push_error("bad json: " + path)
		return {}
	return v


func load_all() -> void:
	rules = load_json("res://data/config/rules.json")
	levels = load_json("res://data/config/levels.json")
	# JSON 数字读进来是浮点数（60.0），而界面里的等级是整数；Godot 4 的 Array.find(60) 找不到 60.0，
	# 选人界面按 → 会一直停在 52（人机对战 / 本地双人 / 练习场选不到 60）。这里统一转成整数。
	if levels.get("levels") is Array:
		levels["levels"] = (levels["levels"] as Array).map(func(x): return int(x))
	if levels.get("default") != null:
		levels["default"] = int(levels["default"])
	difficulty = load_json("res://data/ai/difficulty.json")
	tower = load_json("res://data/config/tower.json")
	tower_floor_apcs = load_json("res://data/tower/floor_apcs.json")
	maps = load_json("res://data/maps.json")
	classes.clear()
	class_order.clear()
	for e in load_json("res://data/classes.json"):
		var info := _class_info(e)
		if info.is_empty():
			continue
		classes[info["id"]] = info
		class_order.append(info["id"])


func _class_info(e: Dictionary) -> Dictionary:
	var cid: String = e["id"]
	var ch := DnfData.character(cid)
	if ch.is_empty():
		push_error("职业数据缺失：%s（运行 tools/build_reference.py）" % cid)
		return {}
	var sk := DnfData.skills(cid)
	var info := e.duplicate()
	info["name"] = ch.get("name", cid)
	info["stats"] = ch.get("fair_pvp_stats", {})
	info["awakening"] = ""
	var actives: Array = []
	for k in sk:
		var s: Dictionary = sk[k]
		if s.get("awakening", false):
			info["awakening"] = s["key"]
			info["awakening_name"] = String(s.get("name", "")).replace(" ", "")
		if s.get("type", "") == "[active]":
			actives.append(s)
	actives.sort_custom(func(a, b): return int(a["id"]) < int(b["id"]))
	info["actives"] = actives
	return info


func skill(cid: String, key: String) -> Dictionary:
	for s in DnfData.skills(cid).values():
		if s.get("key", "") == key:
			return s
	return {}


func level_opts(lv: int) -> Dictionary:
	return {"level": lv, "stat_scale": float(levels.get("stat_scale", {}).get(str(lv), 1.0))}


func map_def(i: int) -> Dictionary:
	return maps[posmod(i, maps.size())] if not maps.is_empty() else {}


## res:// 下的普通图片（game 自带的少量 UI 图）；原版图集用 Res.frame()。
func texture(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path)
	else:
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		if img != null:
			t = ImageTexture.create_from_image(img)
	_tex_cache[path] = t
	return t


## 快捷栏 12 格（技能 key，"" = 空）：用户在“快捷栏设置”里改过的存 user://quickslots/<cid>.json，否则用 data/quickslots 默认。
func quickslots(cid: String) -> Array:
	var q = load_json("user://quickslots/%s.json" % cid) if FileAccess.file_exists("user://quickslots/%s.json" % cid) else null
	if not q is Dictionary:
		return default_quickslots(cid)
	return _pad_slots(q.get("slots", []))


func default_quickslots(cid: String) -> Array:
	var q = load_json("res://data/quickslots/%s.json" % cid)
	return _pad_slots(q.get("slots", []) if q is Dictionary else [])


func save_quickslots(cid: String, slots: Array) -> void:
	DirAccess.make_dir_recursive_absolute("user://quickslots")
	var f := FileAccess.open("user://quickslots/%s.json" % cid, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"slots": slots}, " "))


func reset_quickslots(cid: String) -> void:
	if FileAccess.file_exists("user://quickslots/%s.json" % cid):
		DirAccess.remove_absolute("user://quickslots/%s.json" % cid)


static func _pad_slots(a: Array) -> Array:
	var out: Array = []
	for i in 12:
		out.append(String(a[i]) if i < a.size() and a[i] != null else "")
	return out


## 界面点阵字（Fusion Pixel 12px，OFL）：只用 12 / 24 号（DESIGN.md §2）。
func pixel_font() -> Font:
	if not _tex_cache.has("__pixel"):
		var f: Font = load("res://assets/fonts/fusion-pixel-12px-zh_hans.otf.woff2")
		if f is FontFile:
			(f as FontFile).fallbacks = [ui_font()]
		_tex_cache["__pixel"] = f if f != null else ui_font()
	return _tex_cache["__pixel"]


## 平滑字（苹方）：28 号以上的大标题和对战 HUD。
func ui_font() -> Font:
	if not _tex_cache.has("__font"):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Heiti SC", "Noto Sans CJK SC", "Microsoft YaHei"])
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_tex_cache["__font"] = f
	return _tex_cache["__font"]
