extends "res://scripts/battle/battle.gd"
## 死亡之塔战斗（开发文档“死亡之塔”，DESIGN.md §6.15）。一次挑战 = 同一个 DnfWorld 连续换层：
##   loading（加载画面：塔底图 + 剧情立绘，世界静止）→ dialog（死神 / APC 开场台词，锁输入）→ fight
##   → clear（通关台词、层间回复，可自由移动，走到右侧楼梯上楼）→ fade（黑场换层）→ 下一层 loading …
##   → dead（KO 慢动作 → 结算）/ 最高开放层通关 → done（结算）。暂停菜单“离开死亡之塔”按当前进度结算。
## 玩家角色跨层保留（HP / MP / 冷却 / 增益自然继承），召唤体不跨层；层间按 deathtowerclient.etc 回复表回复。
## 敌人：固定 APC（floor_apcs.json）+ 随机 APC（预算制，死一个补一个）+ 二期怪物（floors.json [monster]，
##   默认用本类的 _spawn_monsters 注入 TowerRun.monster_spawner；同屏上限 monster.max_alive，其余排队，死一个补一个）。
## players = [玩家, 当前目标]：目标 = 最近被玩家打中的活着的敌人，否则最近的活着的敌人（HUD 右上显示它）。

const TowerRunScript := preload("res://scripts/battle/tower_run.gd")

var run: TowerRun
var tcfg: Dictionary = {}
var floor_no := 0
var floor_def: Dictionary = {}
var me: DnfCharacter
var enemies: Array = []          # 本层的敌人（含已倒下、尚未移除的）
var budget_left := 0             # 随机 APC 剩余点数
var tphase := "loading"          # loading / dialog / fight / clear / fade / dead / done
var tphase_ms := 0.0
var floor_t := 0.0               # 本层战斗用时
var dialog_lines: Array = []     # [{speaker, text}]
var dialog_i := 0
var dialog_ms := 0.0
var recover_msg := ""            # 通关回复提示（overlay 显示）
var overlay
var _focus = null                # 玩家最近打中的敌人
var _respawn_ms := 0.0
var _ok_prev := true
var _dead_ms := {}               # 敌人 id → 倒下后经过的毫秒
var _mob_queue: Array = []       # 本层还没出场的怪物 [{mob, x, y, z}]（同屏上限，估）
var _mob_ms := 0.0


func _ready() -> void:
	cfg = Game.match_cfg
	mode = "tower"
	rules = Data.rules
	tcfg = Data.tower
	_load_physics()
	rounds_to_win = 1
	player_sources = [Game.sources_for(0), []]
	slots = [Data.quickslots(cfg["p1"]), []]
	_preload_class(cfg["p1"])
	run = TowerRunScript.load_default()
	run.begin(int(cfg.get("tower_start", 1)))
	if not run.monster_spawner.is_valid():
		run.monster_spawner = _spawn_monsters
	world = DnfWorld.new()
	world.draw_debug = false
	add_child(world)
	world.set_physics_process(false)
	world.shake.connect(shake_for)
	world.hit_resolved.connect(_on_hit_resolved)
	world.hit_resolved.connect(func(hit: Dictionary) -> void:
		var att = hit.get("attacker")
		if (att == me or (att is DnfSummon and att.owner_char == me)) and hit.get("target") in enemies:
			_focus = hit["target"])
	world.map_fx.connect(_on_map_fx)
	world.summon_added.connect(func(s: DnfSummon) -> void: s.damaged.connect(_on_damaged.bind(s)))
	wview = WorldView.new(world)
	wview.show_boxes = Settings.show_boxes
	add_child(wview)
	fx = load("res://scripts/battle/fx.gd").new()
	fx.z_index = 4090
	wview.add_child(fx)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = load("res://scripts/battle/tower_hud.gd").new()
	hud.battle = self
	layer.add_child(hud)
	overlay = load("res://scripts/battle/tower_overlay.gd").new()
	overlay.battle = self
	layer.add_child(overlay)
	if run.cur < 0 or not run.is_ready():
		push_error("死亡之塔：没有可开放的楼层或数据缺失（先运行 tools/build_assets.py --only tower 和 tools/build_tower.py）")
		_finish("quit")
		return
	_enter_floor(run.cur)


# ================================================================== 楼层
func _enter_floor(n: int) -> void:
	floor_no = n
	run.cur = n
	floor_def = run.floors.get(n, {})
	var m := DnfMap.load_map(Res.path("pvf"), String(floor_def.get("map", "")))
	if m == null:
		push_error("死亡之塔：%d 层地图加载失败" % n)
		_finish("quit")
		return
	map = m
	if map_view != null:
		map_view.queue_free()
	map_view = MapView.new()
	add_child(map_view)
	move_child(map_view, 0)   # 与 battle.gd 相同：地图节点在世界之前
	map_view.setup(map)
	map_view.set_floor_number(n)
	stage_y = map.bg_pos + DnfMap.DRAW_DY
	ais = []
	enemies.clear()
	_dead_ms.clear()
	_mob_queue.clear()
	_mob_ms = 0.0
	_focus = null
	if me == null:
		world.set_map(map)
		var p := _entry_point()
		me = world.add_character(cfg["p1"], 0, Vector3(p.x, p.y, 0), 1, _char_opts(0))
		me.damaged.connect(_on_damaged.bind(me))
		me.skill_started.connect(func(sk):
			if sk.data.get("awakening", false) and hud != null:
				hud.show_awakening(sk.data)
			if sk.key == "quickstanding" and wview != null:
				wview.play_effect(me, sk.EFFECT))
	else:
		world.change_map(map, [me])
		var p := _entry_point()
		me.pos = Vector3(p.x, p.y, 0)
		me.vel = Vector3.ZERO
		me.facing = 1
	_spawn_floor_enemies()
	players = [me, enemies[0] if not enemies.is_empty() else me]
	hp_late = [me.hp / maxf(1.0, me.hp_max), 1.0]
	floor_t = 0.0
	winner = -1
	banner = ""
	_set_phase("loading")
	Sfx.music(String(floor_def.get("music", "M_EVILTOWER_01")))
	Sfx.ambient(floor_def.get("ambient", []))
	_update_camera(true)


## 入口：左侧楼梯（DTdeco_stairleft）右边；没有楼梯时取可走区左侧中间。
func _entry_point() -> Vector2:
	var r := map.walk_rect
	var p := Vector2(r.position.x + 90.0, r.get_center().y)
	if map.stair_left != Vector2.INF:
		p = Vector2(map.stair_left.x + 100.0, map.stair_left.y)
	return map.nearest_walkable(p)


func _spawn_floor_enemies() -> void:
	for e in run.fixed_apcs(floor_no):
		_spawn_apc(int(e["id"]), Vector2(e["x"], e["y"]), false)
	budget_left = run.random_budget(floor_no)
	_respawn_ms = 0.0
	_fill_random()
	if run.monster_spawner.is_valid() and not floor_def.get("monsters", []).is_empty():
		for c in run.monster_spawner.call(self, floor_def):
			if c is DnfCharacter:
				enemies.append(c)


## 随机 APC：同时在场不超过出生点数和 random_max_alive；按剩余点数抽。
func _fill_random() -> void:
	var pts: Array = map.spawn_points
	if pts.is_empty() or budget_left <= 0:
		return
	var cap := pts.size()
	if int(tcfg.get("random_max_alive", 0)) > 0:
		cap = mini(cap, int(tcfg["random_max_alive"]))
	var alive_random := enemies.filter(func(c): return c.get_meta("tower_random", false) and c.hp > 0.0).size()
	while alive_random < cap and budget_left > 0:
		var id := run.pick_random(budget_left)
		if id < 0:
			budget_left = 0
			break
		budget_left -= maxi(1, run.apc_point(id))
		var at: Vector2 = pts[(enemies.size() + alive_random) % pts.size()]
		_spawn_apc(id, at, true)
		alive_random += 1


func _spawn_apc(id: int, at: Vector2, random: bool) -> DnfCharacter:
	var o := run.apc_opts(id, floor_no)
	if String(o["cid"]) == "" or not Data.classes.has(String(o["cid"])):
		return null
	var p := map.nearest_walkable(at)
	_preload_class(String(o["cid"]))
	var c := world.add_character(String(o["cid"]), 1, Vector3(p.x, p.y, 0), -1 if p.x > me.pos.x else 1,
		{"level": int(o["level"]), "stat_scale": float(o["stat_scale"]), "weapon": String(o.get("weapon", ""))})
	c.display_name = String(o["name"])
	c.set_meta("tower_apc", id)
	c.set_meta("tower_random", random)
	c.set_meta("tower_face", int(o["face"]))
	c.damaged.connect(_on_damaged.bind(c))
	var cc: Dictionary = tcfg.get("client_coefs", {})
	if cc.get("enabled", false):   # deathtowerclient：APC 伤害系数（作用对象原版没写明，默认关）
		for k in ["physical attack", "magical attack"]:
			if c.stats.has(k):
				c.stats[k] = float(c.stats[k]) * float(cc.get("apc_damage_rate", 1.0))
	var params: Dictionary = Data.difficulty.get(String(o["tier"]), Data.difficulty.get("skilled", {})).duplicate()
	params["brain"] = "apc"
	params["aic"] = String(o["aic"])
	ais.append(AiController.create(c, me, params, 0, Res.path("pvf")))
	enemies.append(c)
	return c


# ------------------------------------------------------------------ 怪物（二期）
## 默认刷怪：floors.json 的怪物按原版坐标生成（DnfSummon.spawn_monster，team 1，属性按 tower.json monster 段 × 楼层系数）；
## 同屏超过 monster.max_alive 的排队，前面的倒下后按 monster.respawn_ms 补位（原版一次刷满；数量多的层 18~20 只，估）。
func _spawn_monsters(_b, fdef: Dictionary) -> Array:
	_mob_queue = fdef.get("monsters", []).duplicate()
	return _fill_monsters()


## 同屏限制：只数 ≤ monster.max_alive，且威胁值合计 ≤ monster.max_threat（至少放 1 只）。
## 威胁值 = .mob HP MAX% × 攻击% × √(1500 / [attack delay])（估）：强韧之玩具士兵 3.4、雷鸣之玩具士兵 3.1 同屏 2 只，哥布林 0.8 可到 8 只。
func _fill_monsters() -> Array:
	var mc: Dictionary = tcfg.get("monster", {})
	var cap := int(mc.get("max_alive", 0))
	var max_threat := float(mc.get("max_threat", 0.0))
	var alive_list := alive_enemies().filter(func(c): return c.has_meta("tower_monster"))
	var alive := alive_list.size()
	var threat := 0.0
	for c in alive_list:
		threat += monster_threat(int(c.get_meta("tower_monster")))
	var out: Array = []
	while not _mob_queue.is_empty() and (cap <= 0 or alive < cap):
		var t := monster_threat(int(_mob_queue[0].get("mob", 0)))
		if max_threat > 0.0 and alive > 0 and threat + t > max_threat:
			break
		var c := _spawn_monster(_mob_queue.pop_front())
		if c != null:
			out.append(c)
			alive += 1
			threat += t
	return out


static func monster_threat(mob_id: int) -> float:
	var key := DnfSummon.mob_key_of(mob_id)
	var ab: Dictionary = DnfData.character("common/mob/" + key).get("mob", {}).get("ability", {}) if key != "" else {}
	var mob: Dictionary = DnfData.character("common/mob/" + key).get("mob", {}) if key != "" else {}
	var atk := maxf(float(ab.get("EQUIPMENT_PHYSICAL_ATTACK", 100)), float(ab.get("EQUIPMENT_MAGICAL_ATTACK", 100)))
	var d = mob.get("attack_delay", 1500)
	var freq := sqrt(1500.0 / maxf(200.0, float(d[0] if d is Array else d)))   # 出手越频繁威胁越大（雷鸣玩具兵 500ms ×1.73）
	return float(ab.get("HP MAX", 100)) / 100.0 * atk / 100.0 * freq


func _spawn_monster(e: Dictionary) -> DnfCharacter:
	var p := map.nearest_walkable(Vector2(float(e.get("x", 0)), float(e.get("y", 0))))
	var c: DnfSummon = DnfSummon.spawn_monster(world, int(e.get("mob", 0)), Vector3(p.x, p.y, float(e.get("z", 0))),
		{"floor": floor_no, "team": 1, "facing": -1 if p.x > me.pos.x else 1})
	if c == null:
		return null
	c.display_name = String(c.mob.get("name", ""))
	c.set_meta("tower_monster", int(e.get("mob", 0)))
	var fi = c.mob.get("face_image")
	if fi is Array and fi.size() >= 2:
		c.set_meta("tower_mob_face", int(fi[1]))
	return c


func alive_enemies() -> Array:
	return enemies.filter(func(c): return is_instance_valid(c) and c.hp > 0.0)


## 本层剩余：活着的敌人 + 排队的怪物 + 随机预算还能出的（按最便宜的点数估）。
func remaining_count() -> int:
	var n := alive_enemies().size() + _mob_queue.size()
	if budget_left > 0:
		var cheapest := 1 << 30
		for id in run.random_ids:
			cheapest = mini(cheapest, maxi(1, run.apc_point(int(id))))
		n += budget_left / cheapest if cheapest < (1 << 30) else 0
	return n


func _floor_cleared() -> bool:
	return alive_enemies().is_empty() and budget_left <= 0 and _mob_queue.is_empty()


# ================================================================== 帧
func _physics_process(_d: float) -> void:
	if world == null or me == null:
		return
	_handle_pause()
	if paused:
		return
	var dt := DnfConst.TICK_MS
	tphase_ms += dt
	match tphase:
		"loading":
			if tphase_ms >= float(tcfg.get("loading_ms", 1800)):
				_start_dialog(floor_def.get("dialog", {}).get("start", []), "fight")
		"dialog":
			_feed_inputs(true)
			_tick_ai(dt, true)
			world.step(dt)
			_advance_dialog(dt)
		"fight":
			_feed_inputs(false)
			_tick_ai(dt, false)
			world.step(dt)
			run.total_ms += dt
			floor_t += dt
			_track_enemies(dt)
			if me.hp <= 0.0:
				_on_dead()
			elif _floor_cleared():
				_on_clear()
		"clear":
			_feed_inputs(false)   # 通关后可以自由移动，走到右侧楼梯上楼（台词照常播放）
			_tick_ai(dt, true)
			world.step(dt)
			_advance_dialog(dt)
			if run.next_open(floor_no) < 0:
				if dialog_i >= dialog_lines.size() and tphase_ms > 1500.0:
					winner = 0
					banner = "result"
					_set_phase("done")
			elif _at_exit():
				_set_phase("fade")
		"fade":
			_feed_inputs(true)
			_tick_ai(dt, true)
			if tphase_ms >= float(tcfg.get("fade_ms", 300)):
				_enter_floor(run.next_open(floor_no))
				return
		"dead":
			_feed_inputs(true)
			_tick_ai(dt, true)
			var slow := tphase_ms < float(rules.get("ko_slow_ms", 1200))
			world.step(dt * (0.3 if slow else 1.0))
			if tphase_ms >= float(rules.get("ko_slow_ms", 1200)) + float(tcfg.get("dead_wait_ms", 2500)):
				_finish("dead")
				return
		"done":
			_feed_inputs(true)
			world.step(dt)
			if tphase_ms >= 2500.0:
				_finish("clear")
				return
	timer_ms = run.total_ms
	_play_frame_sounds()
	_update_target()
	_update_hp_late(dt)
	_update_camera(false)


func _set_phase(p: String) -> void:
	tphase = p
	tphase_ms = 0.0


func _start_dialog(lines: Array, then: String) -> void:
	dialog_lines = lines.duplicate()
	dialog_i = 0
	dialog_ms = 0.0
	_ok_prev = true
	_set_phase("dialog" if then == "fight" else then)
	if then == "fight" and dialog_lines.is_empty():
		_set_phase("fight")
		Sfx.play("fight")


## 台词：每句 dialog_ms 或按 X / Enter 跳到下一句；开场台词说完开打。
func _advance_dialog(dt: float) -> void:
	if dialog_i >= dialog_lines.size():
		return
	dialog_ms += dt
	var held: Dictionary = Inputs.read(player_sources[0])["held"] if not player_sources[0].is_empty() else {}
	var ok: bool = held.has("atk") or Input.is_physical_key_pressed(KEY_ENTER)
	var edge: bool = ok and not _ok_prev
	_ok_prev = ok
	if edge or dialog_ms >= float(tcfg.get("dialog_ms", 2600)):
		dialog_i += 1
		dialog_ms = 0.0
		if dialog_i >= dialog_lines.size() and tphase == "dialog":
			_set_phase("fight")
			Sfx.play("fight")


## 倒下的敌人：计击败数；随机 APC 倒下 2 秒后移除并补位（固定 APC 留到换层）。
func _track_enemies(dt: float) -> void:
	for c in enemies.duplicate():
		if not is_instance_valid(c):
			enemies.erase(c)
			continue
		if c.hp > 0.0:
			continue
		var id: int = c.get_instance_id()
		if not _dead_ms.has(id):
			_dead_ms[id] = 0.0
			run.kills["apc" if c.has_meta("tower_apc") else "monster"] += 1
		_dead_ms[id] += dt
		if c.get_meta("tower_random", false) and _dead_ms[id] > 2000.0:
			_remove_enemy(c)
	if budget_left > 0:
		_respawn_ms += dt
		if _respawn_ms >= float(tcfg.get("random_respawn_ms", 1500)):
			_respawn_ms = 0.0
			_fill_random()
	if not _mob_queue.is_empty():
		_mob_ms += dt
		if _mob_ms >= float(tcfg.get("monster", {}).get("respawn_ms", 800)):
			_mob_ms = 0.0
			enemies.append_array(_fill_monsters())


func _remove_enemy(c) -> void:
	for a in ais.duplicate():
		if a != null and a.me == c:
			ais.erase(a)
	enemies.erase(c)
	if _focus == c:
		_focus = null
	if players.size() > 1 and players[1] == c:
		players[1] = me
	world.remove_character(c)


func _update_target() -> void:
	# 怪物（DnfSummon）倒下后会被世界释放：先清掉失效引用，目标失效时回到玩家（HUD / hp_late 不能拿到已释放的对象）
	enemies = enemies.filter(func(c): return is_instance_valid(c))
	if _focus != null and not is_instance_valid(_focus):
		_focus = null
	if not is_instance_valid(players[1]):
		players[1] = me
	var alive := alive_enemies()
	var t = null
	if _focus != null and is_instance_valid(_focus) and _focus.hp > 0.0:
		t = _focus
	elif not alive.is_empty():
		t = alive[0]
		for c in alive:
			if me.pos.distance_to(c.pos) < me.pos.distance_to(t.pos):
				t = c
	if t != null and players[1] != t:
		players[1] = t
		hp_late[1] = t.hp / maxf(1.0, t.hp_max)
	elif t == null and players[1] == me and not enemies.is_empty():
		players[1] = enemies[-1]


func _on_clear() -> void:
	run.on_floor_clear(floor_no, floor_t)
	var r := run.recovery_for(floor_no, me.hp / maxf(1.0, me.hp_max))
	me.hp = minf(me.hp_max, me.hp + me.hp_max * r.x / 100.0)
	me.mp = minf(me.mp_max, me.mp + me.mp_max * r.y / 100.0)
	recover_msg = ""
	if r.x > 0.0 or r.y > 0.0:
		recover_msg = "HP 恢复 %d%%" % int(r.x) + ("  MP 恢复 %d%%" % int(r.y) if r.y > 0.0 else "")
	Sfx.play("ui_ok")
	_start_dialog(floor_def.get("dialog", {}).get("complete", []), "clear")


## 出口：通关后玩家走到右侧楼梯（DTdeco_stairright 左缘 exit_reach 像素内）。
func _at_exit() -> bool:
	if not me.is_controllable():
		return false
	var x_exit := (map.stair_right.x - 50.0) if map.stair_right != Vector2.INF else map.walk_rect.end.x
	return me.pos.x >= x_exit - float(tcfg.get("exit_reach", 70))


func exit_x() -> float:
	return (map.stair_right.x - 50.0) if map.stair_right != Vector2.INF else map.walk_rect.end.x


func _on_dead() -> void:
	winner = 1
	banner = "result"
	Sfx.play("ko")
	shake(10.0)
	_set_phase("dead")


func _finish(res: String) -> void:
	set_physics_process(false)
	var rep := run.finish(res, String(cfg["p1"]), int(cfg.get("p1_level", 60)))
	rep["records"] = Records.on_tower_end(rep)
	Game.last_result = {"winner": 0 if res == "clear" else 1, "mode": "tower", "p1": cfg["p1"], "p2": "",
		"wins": [0, 0], "time": run.total_ms / 1000.0, "damage": dealt.duplicate(), "tower": rep}
	Game.goto("result")


# ================================================================== 覆盖 battle.gd
func start_round() -> void:
	pass   # 塔没有“重新开始”


func pause_items() -> Array:
	return ["继续", "出招表", "离开死亡之塔"]


func _pause_action(item: String) -> void:
	if item == "离开死亡之塔":
		paused = false
		_finish("quit")


func player_label(i: int) -> String:
	if i == 0:
		return "P1"
	return "怪物" if is_instance_valid(players[1]) and players[1].has_meta("tower_monster") else "APC"
