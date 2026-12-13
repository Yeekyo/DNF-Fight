extends Node
## 本地战绩与决斗场段位（需求 C，存 user://records.json）。段位不加属性，只用于解锁开局等级和闯关对手强度。
## 段位 rank 0~29 = 10级…1级、1段…10段、至尊1…至尊10；门槛 = 原版 etc/pvp_ref.etc [pvp experience]（累计决斗经验）。
## 至尊 10 之后守关战得称号 title 1~5 = 达人 / 名人 / 小霸王 / 霸王 / 斗神（原版按全服排名授予，单机改为守关）。
## 节奏、扣经验、解锁、对手见 data/config/ladder.json。
## 原版美术字：interface2/pvp/pvp_result/pvprank（0~29 段位，30~34 称号，35~39 称号发光版）、interface/pvp_ranksmall（0~34 小图标）。

const PATH := "user://records.json"
const RANK_ART := "interface2/pvp/pvp_result/pvprank"
const RANK_SMALL := "interface/pvp_ranksmall"
const MODES := ["pve", "pvp", "ladder"]
const MAX_RANK := 29

var data: Dictionary = {}
var cfg: Dictionary = {}
var thresholds: Array = []   # thresholds[r] = 到达 rank r 所需累计经验；thresholds[30] = 原版上限


func _ready() -> void:
	cfg = Data.load_json("res://data/config/ladder.json")
	_load_thresholds()
	load_records()


## 原版 [pvp experience]：(档, 经验) 成对，第 g 档 = rank g−1 → 升到 rank g 的累计经验。
func _load_thresholds() -> void:
	thresholds = [0]
	var ref = Res.pvf("etc/pvp_ref.etc")
	var pairs: Array = []
	if ref is Dictionary:
		for s in ref.get("sections", []):
			if s[0] == "[pvp experience]":
				pairs = s[1]
	if pairs.is_empty():   # 缺数据时的回退（同原版数值）
		pairs = [1, 2000, 2, 4000, 3, 10000, 4, 20000, 5, 30000, 6, 45000, 7, 71000, 8, 91000, 9, 120000, 10, 145000,
			11, 155000, 12, 185000, 13, 222000, 14, 290000, 15, 366000, 16, 395000, 17, 403000, 18, 435000, 19, 446000,
			20, 581000, 21, 659000, 22, 726000, 23, 989000, 24, 1155000, 25, 1530000, 26, 1620000, 27, 2031000,
			28, 2270000, 29, 3344000, 30, 9999999]
	for i in range(0, pairs.size() - 1, 2):
		thresholds.append(int(pairs[i + 1]))


# ------------------------------------------------------------------ 存取
func load_records() -> void:
	data = {"version": 1, "classes": {}}
	if FileAccess.file_exists(PATH):
		var v = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if v is Dictionary and v.get("classes") is Dictionary:
			data = v


func save_records() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, " "))


func reset_all() -> void:
	data = {"version": 1, "classes": {}}
	save_records()


func cls(cid: String) -> Dictionary:
	var c: Dictionary = data["classes"].get(cid, {})
	var defaults := {"exp": 0, "rank": 0, "best_rank": 0, "title": 0, "next": {}}
	for k in defaults:
		if not c.has(k):
			c[k] = defaults[k]
	# 死亡之塔（开发文档“死亡之塔”）：最高到达层、通关次数、挑战次数、死亡次数、击败数、各层最快用时、上一次挑战
	var tw: Dictionary = c.get("tower", {})
	var tdef := {"best_floor": 0, "clears": 0, "runs": 0, "deaths": 0, "kills": {"apc": 0, "monster": 0}, "floor_best_ms": {}, "last": {}}
	for k in tdef:
		if not tw.has(k):
			tw[k] = tdef[k]
	c["tower"] = tw
	var modes: Dictionary = c.get("modes", {})
	for m in MODES:
		if not modes.has(m):
			modes[m] = {"w": 0, "l": 0, "d": 0, "streak": 0, "best_streak": 0}
	c["modes"] = modes
	data["classes"][cid] = c
	return c


# ------------------------------------------------------------------ 段位
func rank_name(rank: int, title := 0) -> String:
	if title > 0:
		return String(cfg.get("gauntlet_titles", [])[title - 1])
	if rank < 10:
		return "%d级" % (10 - rank)
	if rank < 20:
		return "%d段" % (rank - 9)
	return "至尊%d" % (rank - 19)


## 段位大字帧（pvprank）：[正常帧, 发光帧或 -1]。
func rank_art(rank: int, title := 0) -> Array:
	if title > 0:
		return [29 + title, 34 + title]
	return [clampi(rank, 0, MAX_RANK), -1]


func rank_small(rank: int, title := 0) -> int:
	return 29 + title if title > 0 else clampi(rank, 0, MAX_RANK)


## 当前档内进度 [已得, 本档跨度]；至尊 10 返回 [1, 1]。
func progress(cid: String) -> Array:
	var c := cls(cid)
	var r := int(c["rank"])
	if r >= MAX_RANK:
		return [1, 1]
	var lo: int = thresholds[r]
	var hi: int = thresholds[r + 1]
	return [int(c["exp"]) - lo, hi - lo]


func wins_needed(rank: int) -> int:
	var n := 1
	for e in cfg.get("wins_per_rank", [[0, 1]]):
		if rank >= int(e[0]):
			n = int(e[1])
	return n


## 本档每胜基础经验 = 档跨度 ÷ 胜场数（估，见 ladder.json）。
func base_gain(rank: int) -> int:
	var r := mini(rank, MAX_RANK - 1)
	return int(ceil(float(thresholds[r + 1] - thresholds[r]) / float(wins_needed(r))))


func streak_bonus(streak: int) -> float:
	var from := int(cfg.get("streak_from", 3))
	if streak < from:
		return 0.0
	return minf(float(cfg.get("streak_max", 0.3)), float(streak - from + 1) * float(cfg.get("streak_step", 0.1)))


func rank_of_exp(exp: int) -> int:
	var r := 0
	while r < MAX_RANK and exp >= int(thresholds[r + 1]):
		r += 1
	return r


## 已解锁的开局等级（按历史最高段位）。
func unlocked_levels(cid: String) -> Array:
	var best := int(cls(cid)["best_rank"])
	var out: Array = []
	for lv in Data.levels.get("levels", [60]):
		if best >= int(cfg.get("unlock_levels", {}).get(str(int(lv)), 0)):   # levels.json 读出来是浮点数
			out.append(int(lv))
	return out


func in_gauntlet(cid: String) -> bool:
	var c := cls(cid)
	return int(c["rank"]) >= MAX_RANK and int(c["title"]) < cfg.get("gauntlet_titles", []).size()


## 闯关对手的连续难度：按 ladder.json difficulty_curve 在段位锚点之间线性插值（0 入门、1 熟练、2 高手）。
func difficulty_at(rank: int) -> float:
	var pts: Array = cfg.get("difficulty_curve", [[0, 0.0], [20, 2.0]])
	if rank <= int(pts[0][0]):
		return float(pts[0][1])
	for i in pts.size() - 1:
		if rank <= int(pts[i + 1][0]):
			var a: Array = pts[i]
			var b: Array = pts[i + 1]
			return lerpf(float(a[1]), float(b[1]), float(rank - int(a[0])) / maxf(1.0, float(int(b[0]) - int(a[0]))))
	return float(pts[-1][1])


## 下一场闯关对手（生成后保存，界面预览和实际对战一致）。
func next_opponent(cid: String) -> Dictionary:
	var c := cls(cid)
	var n: Dictionary = c.get("next", {})
	if not n.is_empty() and not Data.classes.has(String(n.get("class", ""))):   # 旧存档里的对手职业已移除（如暗夜使者）：重新生成
		n = {}
	if n.is_empty():
		var r := int(c["rank"])
		var spec: Dictionary = {}
		if r >= MAX_RANK:
			spec = cfg.get("gauntlet_opponent", {"difficulty": "master", "level": 60})
		else:
			spec = {"difficulty": "%.2f" % difficulty_at(r),
				"level": int(cfg.get("opponent_level", {}).get("after_60" if r >= int(cfg.get("unlock_levels", {}).get("60", 19)) else "before_60", 52))}
		n = {
			"class": Data.class_order[randi() % Data.class_order.size()],
			"difficulty": String(spec.get("difficulty", "skilled")),
			"level": int(spec.get("level", 60)),
			"stage": randi() % maxi(1, Data.maps.size()),
		}
		# 有武器类型的职业（鬼剑士）随机一把武器（原版段位对手装备各异）
		var ct = Res.json("classes/%s.json" % n["class"])
		var wts: Array = ct.get("weapon_types", []) if ct is Dictionary else []
		if not wts.is_empty():
			n["weapon"] = String(wts[randi() % wts.size()]["id"])
		c["next"] = n
		save_records()
	return n


# ------------------------------------------------------------------ 死亡之塔
## 一次挑战结束（tower_battle.gd 调用；rep 见 TowerRun.finish）：更新记录，返回 {new_best, best_floor, new_floor_best: [层]}。
func on_tower_end(rep: Dictionary) -> Dictionary:
	var cid := String(rep.get("cid", ""))
	if cid == "":
		return {}
	var tw: Dictionary = cls(cid)["tower"]
	var before := int(tw["best_floor"])
	tw["runs"] = int(tw["runs"]) + 1
	match String(rep.get("result", "")):
		"clear":
			tw["clears"] = int(tw["clears"]) + 1
		"dead":
			tw["deaths"] = int(tw["deaths"]) + 1
	tw["best_floor"] = maxi(before, int(rep.get("reached", 0)))
	var k: Dictionary = rep.get("kills", {})
	tw["kills"]["apc"] = int(tw["kills"].get("apc", 0)) + int(k.get("apc", 0))
	tw["kills"]["monster"] = int(tw["kills"].get("monster", 0)) + int(k.get("monster", 0))
	var newf: Array = []
	var fb: Dictionary = tw["floor_best_ms"]
	var fm: Dictionary = rep.get("floor_ms", {})
	for f in fm:
		if not fb.has(f) or float(fm[f]) < float(fb[f]):
			fb[f] = int(fm[f])
			newf.append(int(f))
	tw["last"] = {"start": int(rep.get("start", 1)), "reached": int(rep.get("reached", 0)), "result": String(rep.get("result", "")), "ms": int(rep.get("ms", 0))}
	save_records()
	return {"new_best": int(tw["best_floor"]) > before, "best_floor": int(tw["best_floor"]), "new_floor_best": newf}


# ------------------------------------------------------------------ 结算
## 对局结束（battle.gd 调用）：记各模式胜负，闯关模式结算经验 / 段位 / 守关。返回闯关报告（其它模式为空字典）。
## 局域网联机结算（docs/联机设计.md §5）：单独记在各职业的 netplay 段和总计 data.netplay，不计段位、不影响人机 / 双人战绩。
## result.net = {valid, reason, side}；无效局（超时 / 反复断线 / 不同步）只记 invalid。
func on_netplay_end(result: Dictionary) -> Dictionary:
	var net: Dictionary = result.get("net", {})
	var side := int(net.get("side", 0))
	var cid := String(result.get("p%d" % (side + 1), ""))
	var w := int(result.get("winner", -1))
	var key := "invalid" if not net.get("valid", false) else ("d" if w < 0 else ("w" if w == side else "l"))
	var tot: Dictionary = data.get("netplay", {})
	for k in ["w", "l", "d", "invalid"]:
		if not tot.has(k):
			tot[k] = 0
	tot[key] += 1
	data["netplay"] = tot
	if cid != "":
		var c := cls(cid)
		var np: Dictionary = c.get("netplay", {"w": 0, "l": 0, "d": 0, "invalid": 0})
		np[key] = int(np.get(key, 0)) + 1
		c["netplay"] = np
	save_records()
	return {"key": key}


func on_match_end(result: Dictionary) -> Dictionary:
	var mode := String(result.get("mode", ""))
	var winner := int(result.get("winner", -1))
	match mode:
		"pve":
			_count(String(result.get("p1", "")), "pve", winner, 0)
		"pvp":
			_count(String(result.get("p1", "")), "pvp", winner, 0)
			_count(String(result.get("p2", "")), "pvp", winner, 1)
		"ladder":
			var rep := _ladder(String(result.get("p1", "")), winner)
			save_records()
			return rep
	save_records()
	return {}


func _count(cid: String, mode: String, winner: int, side: int) -> void:
	if cid == "":
		return
	var m: Dictionary = cls(cid)["modes"][mode]
	if winner < 0:
		m["d"] += 1
		m["streak"] = 0   # 连胜 = 连续获胜，平局也打断
	elif winner == side:
		m["w"] += 1
		m["streak"] += 1
		m["best_streak"] = maxi(int(m["best_streak"]), int(m["streak"]))
	else:
		m["l"] += 1
		m["streak"] = 0


func _ladder(cid: String, winner: int) -> Dictionary:
	var c := cls(cid)
	_count(cid, "ladder", winner, 0)
	var m: Dictionary = c["modes"]["ladder"]
	var rep := {"cid": cid, "won": winner == 0, "draw": winner < 0,
		"exp_before": int(c["exp"]), "rank_before": int(c["rank"]), "title_before": int(c["title"]),
		"progress_before": progress(cid), "gain": 0, "unlocked": []}
	var levels_before := unlocked_levels(cid)
	var r := int(c["rank"])
	if winner == 0:
		if in_gauntlet(cid):
			c["title"] = int(c["title"]) + 1
		elif r < MAX_RANK:
			var gain := int(round(base_gain(r) * (1.0 + streak_bonus(int(m["streak"])))))
			rep["gain"] = gain
			c["exp"] = mini(int(c["exp"]) + gain, int(thresholds[MAX_RANK]))
	elif winner == 1 and r >= int(cfg.get("loss_from_rank", 28)) and not in_gauntlet(cid):   # 守关战输了不扣经验
		var loss := int(round(base_gain(r) * float(cfg.get("loss_ratio", 0.333))))
		var floor_exp: int = thresholds[int(cfg.get("loss_from_rank", 28))]
		var before := int(c["exp"])
		c["exp"] = maxi(floor_exp, before - loss)
		rep["gain"] = int(c["exp"]) - before
	c["rank"] = rank_of_exp(int(c["exp"]))
	c["best_rank"] = maxi(int(c["best_rank"]), int(c["rank"]))
	c["next"] = {}   # 打完换下一个对手
	rep["exp_after"] = int(c["exp"])
	rep["rank_after"] = int(c["rank"])
	rep["title_after"] = int(c["title"])
	rep["progress_after"] = progress(cid)
	rep["promoted"] = int(c["rank"]) > int(rep["rank_before"]) or int(c["title"]) > int(rep["title_before"])
	rep["demoted"] = int(c["rank"]) < int(rep["rank_before"])
	for lv in unlocked_levels(cid):
		if not lv in levels_before:
			rep["unlocked"].append(lv)
	return rep
