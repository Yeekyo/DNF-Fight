class_name TowerRun
extends RefCounted
## 死亡之塔一次挑战的逻辑（不依赖场景，可 headless 测试）：楼层序列、每层敌人计划、随机 APC 抽取、APC 强度、层间回复、统计。
## 数据：assets_gen/tower/floors.json、apc_pool.json（tools/build_tower.py 生成）、data/tower/floor_apcs.json（每层固定 APC）、
##       data/config/tower.json（规则与估值）、data/config/levels.json（等级曲线）。见开发文档“死亡之塔”。
## 二期怪物：monster_spawner（Callable(battle, floor_def) -> Array[DnfCharacter]）注入后，tower.json open_types 加上 monster / mixed，
##           TowerBattle 进层时调用它刷 floor_def["monsters"]；未注入时怪物一律跳过。

var floors := {}          # 层号 → 楼层定义（floors.json 一项）
var order: Array = []     # 全部层号（升序）
var pool := {}            # "APC 编号" → {id, aic, name, job, grow, level, point, face, cid}
var random_ids: Array = []
var floor_apcs := {}      # "层号" → {apcs, evidence, note}
var cfg := {}
var levels := {}
var recovery: Array = []
var monster_spawner: Callable = Callable()
var rng := RandomNumberGenerator.new()

# 本次挑战
var start_floor := 1
var cur := 0
var reached := 0          # 已通关的最高层
var cleared: Array = []   # 本次通关的层
var kills := {"apc": 0, "monster": 0}
var floor_ms := {}        # 层号 → 用时
var total_ms := 0.0
var result := ""          # dead / quit / clear


static func create(floors_data: Dictionary, pool_data: Dictionary, floor_apcs_data: Dictionary, tower_cfg: Dictionary, levels_cfg: Dictionary) -> TowerRun:
	var r := TowerRun.new()
	for f in floors_data.get("floors", []):
		r.floors[int(f["floor"])] = f
	r.order = r.floors.keys()
	r.order.sort()
	r.recovery = floors_data.get("recovery", [])
	r.pool = pool_data.get("apcs", {})
	r.random_ids = pool_data.get("random", [])
	r.floor_apcs = floor_apcs_data.get("floors", {})
	r.cfg = tower_cfg
	r.levels = levels_cfg
	return r


## 游戏里用：从 Res / Data 读全部数据。
static func load_default() -> TowerRun:
	var fl = Res.json("tower/floors.json")
	var pl = Res.json("tower/apc_pool.json")
	return create(fl if fl is Dictionary else {}, pl if pl is Dictionary else {}, Data.tower_floor_apcs, Data.tower, Data.levels)


func is_ready() -> bool:
	return not floors.is_empty() and not pool.is_empty()


# ------------------------------------------------------------------ 楼层序列
func is_open(n: int) -> bool:
	return floors.has(n) and String(floors[n].get("type", "")) in cfg.get("open_types", ["apc"])


func open_floors() -> Array:
	return order.filter(func(n): return is_open(n))


## n 及之后第一个开放层（没有返回 -1）。
func first_open_from(n: int) -> int:
	for k in order:
		if k >= n and is_open(k):
			return k
	return -1


func next_open(n: int) -> int:
	return first_open_from(n + 1)


## 起始层选项：[{floor, need_rank, unlocked, start}]（start = 实际开始的开放层，-1 = 之后没有开放层）。
func start_options(best_rank: int) -> Array:
	var out: Array = []
	for e in cfg.get("start_unlock", [[1, 0]]):
		var f := int(e[0])
		out.append({"floor": f, "need_rank": int(e[1]), "unlocked": best_rank >= int(e[1]), "start": first_open_from(f)})
	return out


func begin(start: int) -> void:
	start_floor = start
	cur = first_open_from(start)
	reached = 0
	cleared.clear()
	kills = {"apc": 0, "monster": 0}
	floor_ms.clear()
	total_ms = 0.0
	result = ""


# ------------------------------------------------------------------ 敌人
## 该层固定 APC：[{id, x, y}]（编号来自 floor_apcs.json，位置来自地图 [ai character] 的位）。
func fixed_apcs(n: int) -> Array:
	var f: Dictionary = floors.get(n, {})
	var ids: Array = floor_apcs.get(str(n), {}).get("apcs", [])
	var slots: Array = f.get("apcs", [])
	var out: Array = []
	for i in mini(ids.size(), slots.size()):
		if pool.has(str(int(ids[i]))):
			out.append({"id": int(ids[i]), "x": float(slots[i]["x"]), "y": float(slots[i]["y"])})
	return out


func random_budget(n: int) -> int:
	return int(floors.get(n, {}).get("random", {}).get("budget", 0))


## 从随机池抽一个点数不超过 budget_left 的 APC；没有抽得起的返回 -1。
func pick_random(budget_left: int) -> int:
	var cands: Array = random_ids.filter(func(id): return int(pool[str(int(id))]["point"]) <= budget_left)
	if cands.is_empty():
		return -1
	return int(cands[rng.randi() % cands.size()])


func apc_point(id: int) -> int:
	return int(pool.get(str(id), {}).get("point", 0))


## 生成 APC 的参数：转职 cid、原等级（决定技能）、属性倍率（等级曲线 × 楼层系数）、原名、aic、AI 档。
func apc_opts(id: int, n: int) -> Dictionary:
	var a: Dictionary = pool.get(str(id), {})
	var lv := int(a.get("level", 60))
	return {"cid": String(a.get("cid", "")), "level": lv, "stat_scale": level_scale(lv) * floor_scale(n),
		"name": String(a.get("name", "")), "aic": String(a.get("aic", "")), "tier": ai_tier(n), "face": int(a.get("face", -1)),
		"weapon": String(a.get("weapon", ""))}   # 鬼剑士 APC：原版 [equipment] 的武器类型（空 = 职业默认）


## levels.json 的 stat_scale 按等级线性插值；最低档以下按前两档斜率外推（不低于 level_min_scale），最高档以上不再增加。
func level_scale(lv: int) -> float:
	var pts: Array = []
	for k in levels.get("stat_scale", {}):
		pts.append([float(k), float(levels["stat_scale"][k])])
	pts.sort_custom(func(a, b): return a[0] < b[0])
	if pts.is_empty():
		return 1.0
	if pts.size() == 1 or lv >= pts[-1][0]:
		return pts[-1][1]
	if lv <= pts[0][0]:
		var slope: float = (pts[1][1] - pts[0][1]) / (pts[1][0] - pts[0][0])
		return maxf(float(cfg.get("level_min_scale", 0.35)), pts[0][1] - (pts[0][0] - lv) * slope)
	for i in pts.size() - 1:
		if lv <= pts[i + 1][0]:
			return lerpf(pts[i][1], pts[i + 1][1], (lv - pts[i][0]) / (pts[i + 1][0] - pts[i][0]))
	return 1.0


func floor_scale(n: int) -> float:
	return 1.0 + (n - 1) * float(cfg.get("floor_scale_per_floor", 0.0075))


func ai_tier(n: int) -> String:
	var t := "skilled"
	for e in cfg.get("ai_tiers", []):
		if n >= int(e[0]):
			t = String(e[1])
	return t


# ------------------------------------------------------------------ 层间
## 通关第 n 层后的回复：Vector2(HP 回复 % 最大 HP, MP 回复 %)。41 层起（max stair 40）不回复。
func recovery_for(n: int, hp_ratio: float) -> Vector2:
	for r in recovery:
		if n >= int(r["from"]) and n <= int(r["to"]):
			var pct := hp_ratio * 100.0
			for band in r["hp"]:
				if pct >= float(band[0]) and pct < float(band[1]):
					return Vector2(float(band[2]), float(r["mp"]))
			return Vector2(0.0, float(r["mp"]))
	return Vector2.ZERO


func on_floor_clear(n: int, ms: float) -> void:
	reached = maxi(reached, n)
	cleared.append(n)
	floor_ms[str(n)] = ms


## 结束：返回报告（Records.on_tower_end 记录）。
func finish(res: String, cid: String, level: int) -> Dictionary:
	result = res
	return {"cid": cid, "level": level, "start": start_floor, "reached": reached, "cleared": cleared.duplicate(),
		"last_floor": cur, "result": res, "ms": total_ms, "kills": kills.duplicate(), "floor_ms": floor_ms.duplicate()}
