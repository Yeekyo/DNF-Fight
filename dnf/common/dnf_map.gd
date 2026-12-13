class_name DnfMap
extends RefCounted
## 原版决斗场地图（.map）的逻辑数据 + 渲染清单。读 build_assets.py 导出的 PVF JSON（pvf_root 下 <路径>.json）。
## 坐标（2026-12-12 用决斗场录像校准，见开发文档 §5.4）：
##   地图坐标 M = 世界坐标 = .map 里 [animation] / [passive object] / 出生区域用的坐标；角色也用它。
##   地砖坐标 T（.til 的 [pass type] 网格、地砖画布）= M + bg_pos（[background pos]，10 张图都是 80）。
##   屏幕：地砖画布顶端 y = bg_pos − 镜头y；物件 / 角色 y = M + bg_pos + DRAW_DY − 镜头y。
##
## 地砖 .til：一张 224×480 的地砖图（[IMAGE] IMG + 帧号）+ [pass type] 14×30 网格（每格 16px，0 可走，其它不可走）；
##   [img pos] n：地砖图向上偏移 n 像素（亨顿玛尔酒馆等 560 高的地砖图）。
## [pvp start area] / [pvp practice start area]：每 4 个数一组 (x, y, w, h)；最后两组分别是左右两方的出生区域。
## [animation]：每 5 个数一组 (ani, 图层, x, y, z)；[background animation] 的 [ani info]：(ani, 图层, 顺序)，横向平铺。
## [passive object]：每 4 个数一组 (passiveobject.lst 编号, x, y, z)；[pass type] 为 [do not pass] 的是挡路障碍。
## 图层：distantback（远景，far sight scroll%）、middleback（中景，middle sight scroll%）、closeback（近背景）、
##       bottom（贴地，在角色下）、normal（与角色按纵深排序）、close（前景，near sight scroll%）。

const DRAW_DY := 150.0       # 录像校准：物件 / 角色相对地砖画布的纵向偏移（死亡之塔、热血八番街两帧对比）
const TILE_W := 224.0
const TILE_H := 480.0
const CELL := 16.0
const COLS := 14
const ROWS := 30

var file := ""
var root := ""                 # pvf JSON 根目录（绝对路径或 res://）
var tiles: Array = []          # [{img, idx, img_pos}]
var pass_grid: Array = []      # 行优先，ROWS 行 × (COLS × 地砖数) 列，true = 可走
var width := 0.0
var bg_pos := 80.0
var scroll := {"far": 100.0, "middle": 100.0, "near": 100.0}
var walk_rect := Rect2()       # 可走区域外接矩形（地图坐标 M）
var starts: Array = []         # [Vector2 左方, Vector2 右方]
var practice_starts: Array = []
var anims: Array = []          # [{ani: pvf 路径, layer, x, y, z}]
var bg_anims: Array = []       # [{ani, layer, order}]
var objects: Array = []        # [{obj: pvf 路径, ani: pvf 路径或 "", layer, x, y, z, block: bool, width: [w, d]}]
var obstacles: Array = []      # 挡路障碍的世界 AABB（只用 x / y）
var dyn_objects: Array = []    # 有玩法的物件（陷阱 / 可破坏 / 妖精生成器）：[{obj, x, y, z}]，由 DnfWorld 建 DnfMapObject，不进 objects / obstacles
var sounds: Array = []
var map_name := ""
## 死亡之塔楼层（map/deadtower/NNNf.map；决斗场地图里没有这些段）：
var start_areas_raw: Array = []   # [pvp start area] 全部矩形 [Rect2]（塔楼层多为全 0）
var tower_apcs: Array = []        # [ai character]：[{id, x, y, z}]（本客户端 id 被私服统一改成 5416，实际 APC 见 floor_apcs.json）
var tower_monsters: Array = []    # [monster]：[{mob, level, x, y, z}]（二期怪物系统用）
var apc_random_point := 0         # [apc random point]：随机 APC 点数预算
var spawn_points: Array = []      # [monster spawn pos]：[Vector2]（随机 APC 出生点）
var pathgates: Array = []         # [pathgate pos]：4 个 Vector2（推断为左 / 右 / 上 / 下门，地砖坐标，估）
var loading_image := ""           # [map loading image path]：剧情立绘（assets_gen/img 相对路径，无扩展名）
var npcs: Array = []              # [NPC]：[{id, side, x, y, z, ani}]（死亡之塔的死神 1001；ani = npc.lst → .npc 的 [field animation]，只画不参与判定）
var stair_left := Vector2.INF     # 入口楼梯（DTdeco_stairleft，5104）的地图坐标
var stair_right := Vector2.INF    # 出口楼梯（DTdeco_stairright，5105）
var banners: Array = []           # 层数标识牌（DTdeco_banner，5108）的地图坐标 [Vector2]

static var _po_list := {}


static func load_map(pvf_root: String, map_file: String) -> DnfMap:
	var m := DnfMap.new()
	m.root = pvf_root
	m.file = map_file.to_lower()
	var d = m._json(m.file)
	if not d is Dictionary:
		push_warning("DnfMap: missing %s" % map_file)
		return null
	m._parse(d.get("sections", []))
	return m


func _json(rel: String):
	var p := root.path_join(rel.to_lower() + ".json")
	if not FileAccess.file_exists(p):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(p))


func _rel(path: String, base_file: String) -> String:
	return base_file.get_base_dir().path_join(path.replace("\\", "/")).simplify_path().to_lower()


func _parse(secs: Array) -> void:
	var cur_ani := {}
	for e in secs:
		var t: String = e[0]
		var v: Array = e[1]
		match t:
			"[background pos]":
				bg_pos = float(v[0])
			"[far sight scroll]":
				scroll["far"] = float(v[0])
			"[middle sight scroll]":
				scroll["middle"] = float(v[0])
			"[near sight scroll]":
				scroll["near"] = float(v[0])
			"[tile]":
				for p in v:
					_add_tile(_rel(String(p), file))
			"[pvp start area]":
				starts = _areas(v)
				for i in range(0, v.size() - 3, 4):
					start_areas_raw.append(Rect2(float(v[i]), float(v[i + 1]), float(v[i + 2]), float(v[i + 3])))
			"[pvp practice start area]":
				practice_starts = _areas(v)
			"[filename]":
				cur_ani = {"ani": _rel(String(v[0]), file), "layer": "[distantback]", "order": "[below]"}
				bg_anims.append(cur_ani)
			"[layer]":
				if not cur_ani.is_empty():
					cur_ani["layer"] = String(v[0])
			"[order]":
				if not cur_ani.is_empty():
					cur_ani["order"] = String(v[0])
			"[animation]":
				for i in range(0, v.size() - 4, 5):
					anims.append({"ani": _rel(String(v[i]), file), "layer": String(v[i + 1]),
						"x": float(v[i + 2]), "y": float(v[i + 3]), "z": float(v[i + 4])})
			"[passive object]":
				for i in range(0, v.size() - 3, 4):
					_add_object(int(v[i]), float(v[i + 1]), float(v[i + 2]), float(v[i + 3]))
			"[sound]":
				sounds = v.duplicate()
			"[map name]":
				map_name = String(v[0])
			"[ai character]":
				for i in range(0, v.size() - 7, 8):
					tower_apcs.append({"id": int(v[i]), "x": float(v[i + 1]), "y": float(v[i + 2]), "z": float(v[i + 3])})
			"[monster]":
				for i in range(0, v.size() - 9, 10):
					tower_monsters.append({"mob": int(v[i]), "level": int(v[i + 2]), "x": float(v[i + 3]), "y": float(v[i + 4]), "z": float(v[i + 5])})
			"[apc random point]":
				apc_random_point = int(v[0])
			"[monster spawn pos]":
				for i in (int(v[0]) if not v.is_empty() else 0):
					if 2 + i * 3 < v.size():
						spawn_points.append(Vector2(float(v[1 + i * 3]), float(v[2 + i * 3])))
			"[pathgate pos]":
				for i in range(0, v.size() - 1, 2):
					pathgates.append(Vector2(float(v[i]), float(v[i + 1])))
			"[map loading image path]":
				loading_image = String(v[0]).replace("\\", "/").to_lower().trim_prefix("sprite/").trim_suffix(".img")
			"[NPC]":
				for i in range(0, v.size() - 4, 5):
					npcs.append({"id": int(v[i]), "side": String(v[i + 1]), "x": float(v[i + 2]), "y": float(v[i + 3]), "z": float(v[i + 4]),
						"ani": _npc_ani(int(v[i]))})
	width = tiles.size() * TILE_W
	_build_walk_rect()
	# 出生区域可能压在地砖障碍上（死亡之塔右方），挪到最近的可走格中心
	starts = starts.map(func(p): return nearest_walkable(p))
	practice_starts = practice_starts.map(func(p): return nearest_walkable(p))


func _add_tile(til: String) -> void:
	var d = _json(til)
	var img := ""
	var idx := 0
	var img_pos := 0.0
	var grid: Array = []
	if d is Dictionary:
		for e in d.get("sections", []):
			if e[0] == "[IMAGE]":
				img = String(e[1][0]).replace("\\", "/").to_lower().trim_suffix(".img")
				idx = int(e[1][1])
			elif e[0] == "[pass type]":
				grid = e[1]
			elif e[0] == "[img pos]":
				img_pos = float(e[1][0])
	tiles.append({"img": img, "idx": idx, "img_pos": img_pos})
	var ti := tiles.size() - 1
	for r in ROWS:
		if pass_grid.size() <= r:
			pass_grid.append([])
		for c in COLS:
			var k := r * COLS + c
			pass_grid[r].append(k < grid.size() and int(grid[k]) == 0)
	if grid.is_empty():  # 没有网格数据：按中间一段可走（估）
		for r in range(11, 29):
			for c in COLS:
				pass_grid[r][ti * COLS + c] = true


func _areas(v: Array) -> Array:
	var out := []
	for i in range(0, v.size() - 3, 4):
		out.append(Vector2(float(v[i]) + float(v[i + 2]) / 2.0, float(v[i + 1]) + float(v[i + 3]) / 2.0))
	return out.slice(-2) if out.size() > 2 else out


func _build_walk_rect() -> void:
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for r in pass_grid.size():
		for c in pass_grid[r].size():
			if pass_grid[r][c]:
				x0 = minf(x0, c * CELL)
				x1 = maxf(x1, (c + 1) * CELL)
				y0 = minf(y0, r * CELL)
				y1 = maxf(y1, (r + 1) * CELL)
	walk_rect = Rect2(x0, y0 - bg_pos, x1 - x0, y1 - y0) if x0 < INF else Rect2(0, 176 - bg_pos, width, 288)


## 某点（地图坐标）是否可走（地砖网格在地砖坐标 T = y + bg_pos）。
func walkable(x: float, y: float) -> bool:
	var r := int(floor((y + bg_pos) / CELL))
	var c := int(floor(x / CELL))
	return r >= 0 and r < pass_grid.size() and c >= 0 and c < pass_grid[r].size() and pass_grid[r][c]


## 离 p 最近的可走格中心（p 本身可走时原样返回）；按圈向外搜索。
func nearest_walkable(p: Vector2) -> Vector2:
	if walkable(p.x, p.y):
		return p
	var c0 := int(floor(p.x / CELL))
	var r0 := int(floor((p.y + bg_pos) / CELL))
	for ring in range(1, 40):
		var best := Vector2.INF
		for dr in range(-ring, ring + 1):
			for dc in range(-ring, ring + 1):
				if maxi(absi(dr), absi(dc)) != ring:
					continue
				var q := Vector2((c0 + dc + 0.5) * CELL, (r0 + dr + 0.5) * CELL - bg_pos)
				if walkable(q.x, q.y) and (best == Vector2.INF or q.distance_to(p) < best.distance_to(p)):
					best = q
		if best != Vector2.INF:
			return best
	return p


## NPC 的站立动画：npc/npc.lst 编号 → .npc 的 [field animation]（相对 .npc 所在目录）；查不到返回空。
func _npc_ani(id: int) -> String:
	var lst = _json("npc/npc.lst")
	if not lst is Dictionary or lst.get("sections", []).is_empty():
		return ""
	var v: Array = lst["sections"][0][1]
	for i in range(0, v.size() - 1, 2):
		if int(v[i]) == id:
			var path := "npc/" + String(v[i + 1]).replace("\\", "/").to_lower()
			var d = _json(path)
			if d is Dictionary:
				for e in d.get("sections", []):
					if e[0] == "[field animation]" and not (e[1] as Array).is_empty():
						return _rel(String(e[1][0]), path)
			return ""
	return ""


func _po_path(id: int) -> String:
	if _po_list.is_empty():
		var d = _json("passiveobject/passiveobject.lst")
		if d is Dictionary and not d.get("sections", []).is_empty():
			var v: Array = d["sections"][0][1]
			for i in range(0, v.size() - 1, 2):
				_po_list[int(v[i])] = "passiveobject/" + String(v[i + 1]).replace("\\", "/").to_lower()
	return _po_list.get(id, "")


func _add_object(id: int, x: float, y: float, z: float) -> void:
	var path := _po_path(id)
	if path == "":
		return
	if DnfMapObject.kind_for(path) != "":
		dyn_objects.append({"obj": path, "x": x, "y": y, "z": z})
		return
	var d = _json(path)
	if not d is Dictionary:
		return
	var o := {"obj": path, "id": id, "ani": "", "layer": "[normal]", "x": x, "y": y, "z": z, "block": false, "width": [0, 0]}
	for e in d.get("sections", []):
		match e[0]:
			"[basic motion]":
				o["ani"] = _rel(String(e[1][0]), path)
			"[layer]":
				o["layer"] = String(e[1][0])
			"[pass type]":
				o["block"] = String(e[1][0]) == "[do not pass]"
			"[width]":
				o["width"] = e[1]
	objects.append(o)
	if path.contains("dtdeco_stairleft"):
		stair_left = Vector2(x, y)
	elif path.contains("dtdeco_stairright"):
		stair_right = Vector2(x, y)
	elif path.contains("dtdeco_banner"):
		banners.append(Vector2(x, y))
	if o["block"]:
		var w: Array = o["width"]
		obstacles.append(AABB(Vector3(x - float(w[0]) / 2.0, y - float(w[1]) / 2.0, 0), Vector3(float(w[0]), float(w[1]), 200)))
