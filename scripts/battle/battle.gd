extends Node2D
## 对局：每个物理帧（60Hz）驱动 DnfWorld.step()，负责输入映射、回合流程、镜头、音效、练习场。
## 战斗逻辑全部在 dnf/common（DnfWorld / DnfCharacter）；画面由 WorldView 读取逻辑状态绘制。
## 流程：intro（开场字幕，锁输入）→ fight → ko（慢动作）/ timeup → 下一局或结算。

const FALLBACK_STAGE_Y := 390.0      # 地图加载失败时的占位场景：纵深 y=0 在屏幕上的位置
const DUMMY_NAMES := ["站立", "跳跃", "走动", "AI 入门", "AI 熟练", "AI 高手"]
const DUMMY_AI := {3: "beginner", 4: "skilled", 5: "master"}
const RANDOM_PVP_MUSIC := ["pvp_area", "pvp_gate", "pvp_bwanga", "pvp_counter", "pvp_odesa", "pvp_pub", "pvp_tower"]

var cfg: Dictionary
var mode := "pve"
var rules: Dictionary
var world: DnfWorld
var map: DnfMap = null
var map_view: MapView
var stage_y := FALLBACK_STAGE_Y      # 镜头 y=0 时，世界 y=0 在屏幕上的 y（= 地图 bg_pos + DnfMap.DRAW_DY）
const CAM_FOCUS_Y := 400.0           # 纵向镜头：让双方平均位置停在屏幕这个高度附近（估）
const CAM_BOTTOM := 540.0            # 可走区最下沿至少露到屏幕这个 y（底部 HUD 之上）
var wview: WorldView
var fx
var hud
var players: Array = []
var ais: Array = [null, null]        # AiController（人机对战的 P2、练习场的 AI 木桩）
var player_sources: Array = [[], []]
var slots: Array = [[], []]
var hp_late := [1.0, 1.0]
var rounds_to_win := 1
var wins := [0, 0]
var round_no := 1
var timer_ms := 0.0
var phase := "intro"
var phase_ms := 0.0
var winner := -1
var banner := ""                     # 横幅美术字（hud.gd _center_text）：round / practice / timeup / result / ""
## 开场倒计时：原版 common/etc/animation/pvpstartcount.ani（3 → 2 → 1 → 开始!!!），“开始!!!”出现即开打，之后继续播完淡出。
const START_ANI := "common/etc/animation/pvpstartcount.ani"
const ROUND_TITLE_MS := 1000.0       # 多局制时倒计时前先显示“第 N 局”（估）
var start_ani: Dictionary = {}
var start_at_ms := 3480.0            # 倒计时开始到“开始!!!”的时间（由 ani 算出）
var start_total_ms := 4640.0
var countdown_ms := -1.0             # 倒计时已播放时间；-1 = 不显示
var banner_sub := ""                 # 旧接口（不再显示）
var paused := false
var pause_idx := 0
var pause_page := ""
var pause_owner := 0
var pause_movelist: MovelistView = null   # 暂停里的出招表（DESIGN.md §6.5）
var training_pause := false
var step_once := false
var dummy_mode := 0
var cam_x := 0.0
var cam_y := 0.0
var shake_amt := 0.0
var total_ms := 0.0
var dealt := [0, 0]                  # 整场比赛双方造成的总伤害（结算显示）
var view_idx := 0                    # 本机玩家（镜头跟随、底部 HUD）：本地对战固定 P1；联机加入方 = 1

var _slot_prev := [{}, {}]
var _start_prev := false
var _unpause_on_release := false
var _fkeys_prev := {}
var _sound_track := {}
var _dummy_ms := 0.0
var _dummy_idle_ms := 0.0


func setup(_params: Dictionary) -> void:
	pass


func _ready() -> void:
	cfg = Game.match_cfg
	mode = cfg.get("mode", "pve")
	rules = Data.rules
	_load_physics()
	rounds_to_win = 1 if mode in ["training", "ladder"] else Settings.rounds_to_win   # 闯关固定单局
	_load_start_ani()
	player_sources = [Game.sources_for(0), Game.sources_for(1)]
	for i in 2:
		slots[i] = Data.quickslots(cfg["p%d" % (i + 1)])
	_preload_class(cfg["p1"])
	_preload_class(cfg["p2"])
	var md: Dictionary = Data.map_def(int(cfg.get("stage", 0)))
	map = DnfMap.load_map(Res.path("pvf"), md.get("file", ""))
	if map != null:
		stage_y = map.bg_pos + DnfMap.DRAW_DY
		map_view = MapView.new()
		add_child(map_view)
		map_view.setup(map)
	else:
		push_warning("地图加载失败，使用占位场景：%s" % md.get("file", ""))
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = load("res://scripts/battle/hud.gd").new()
	hud.battle = self
	layer.add_child(hud)
	start_round()
	_start_music()


func _load_start_ani() -> void:
	var a = Res.pvf(START_ANI)
	if not a is Dictionary:
		return
	start_ani = a
	var t := 0.0
	var found := false
	for f in a.get("frames", []):
		var img = f.get("img")
		if not found and img is Array and int(img[1]) == 3:   # 第 3 帧图 =“开始!!!”
			start_at_ms = t
			found = true
		t += float(f.get("delay", 0))
	start_total_ms = t


func _start_music() -> void:
	if mode == "training":
		Sfx.music("pvp_practice")
		return
	var m: String = Data.map_def(int(cfg.get("stage", 0))).get("music", "RM_PVP")
	if m == "RM_PVP":
		m = RANDOM_PVP_MUSIC[randi() % RANDOM_PVP_MUSIC.size()]
	Sfx.music(m)
	if map != null:  # 地图 [sound]：第一个通常是音乐，其余是环境音
		Sfx.ambient(map.sounds.filter(func(id): return not String(id).begins_with("M_") and not String(id).begins_with("RM_")))


func _exit_tree() -> void:
	Sfx.ambient([])


## 开局前把职业外观和动作用到的图集读进缓存，避免对战中第一次放技能时卡顿。
## 角色选项：等级（属性缩放）+ 剑魂武器类型（match_cfg 的 p1_weapon / p2_weapon，空 = 默认太刀）。
func _char_opts(i: int) -> Dictionary:
	var o := Data.level_opts(int(cfg.get("p%d_level" % (i + 1), 60)))
	o["weapon"] = String(cfg.get("p%d_weapon" % (i + 1), ""))
	return o


func _preload_class(cid: String) -> void:
	var c = Res.json("classes/%s.json" % cid)
	if c is Dictionary:
		for a in c.get("appearance", []):
			Res.atlas(String(a["img"]))
		for layers in c.get("weapon_appearance", {}).values():
			for a in layers:
				Res.atlas(String(a["img"]))
	_preload_dir("res://dnf/%s/data/ani" % cid, cid)


func _preload_dir(dir: String, cid: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if not f.ends_with(".json"):
			continue
		var data = DnfData.load_json(dir.path_join(f))
		if not data is Dictionary:
			continue
		for fr in data.get("frames", []):
			var im = fr.get("img")
			if im is Array and not String(im[0]).contains("%"):
				Res.atlas(String(im[0]))
	for sub in d.get_directories():
		_preload_dir(dir.path_join(sub), cid)


# ================================================================== 回合
func start_round() -> void:
	if wview:
		wview.queue_free()
	if world:
		world.queue_free()
	world = DnfWorld.new()
	world.draw_debug = false
	add_child(world)
	world.set_physics_process(false)    # 由本节点逐帧调用 step()（必须在 add_child 之后，ready 时会被重新打开）
	world.shake.connect(shake_for)
	_world_created()
	world.set_map(map)
	var r: Rect2 = world.stage_rect
	var cx := r.get_center().x
	var spawn := [Vector2(cx - 150, r.get_center().y), Vector2(cx + 150, r.get_center().y)]
	if map != null:
		var s: Array = map.practice_starts if mode == "training" and map.practice_starts.size() == 2 else map.starts
		if s.size() == 2:
			spawn = s
	players = [
		world.add_character(cfg["p1"], 0, Vector3(spawn[0].x, spawn[0].y, 0), 1, _char_opts(0)),
		world.add_character(cfg["p2"], 1, Vector3(spawn[1].x, spawn[1].y, 0), -1, _char_opts(1)),
	]
	for c in players:
		c.damaged.connect(_on_damaged.bind(c))
	world.summon_added.connect(func(s: DnfSummon) -> void: s.damaged.connect(_on_damaged.bind(s)))   # 召唤体受击也出伤害数字
	_make_ai()
	world.hit_resolved.connect(_on_hit_resolved)
	world.map_fx.connect(_on_map_fx)
	for c in players:
		c.skill_started.connect(func(sk):
			if sk.data.get("awakening", false) and hud != null:
				hud.show_awakening(sk.data)
			if sk.key == "quickstanding" and wview != null:
				wview.play_effect(c, sk.EFFECT))
	wview = WorldView.new(world)
	wview.show_boxes = Settings.show_boxes
	add_child(wview)
	fx = load("res://scripts/battle/fx.gd").new()
	fx.z_index = 4090
	wview.add_child(fx)
	cam_x = cx - 400.0
	hp_late = [1.0, 1.0]
	timer_ms = float(rules.get("round_ms", 180000))
	phase = "intro"
	phase_ms = 0.0
	countdown_ms = -1.0
	winner = -1
	banner = ""
	banner_sub = ""
	_sound_track.clear()
	_slot_prev = [{}, {}]
	_update_camera(true)


func _physics_process(_d: float) -> void:
	if world == null:
		return
	_handle_pause()
	if paused:
		return
	if mode == "training":
		_training_keys()
		if training_pause and not step_once:
			return
		step_once = false
	_sim_tick(DnfConst.TICK_MS)


## 子类钩子：新回合的 DnfWorld 刚创建、还没加地图和角色（联机在这里设 world.rng 种子）。
func _world_created() -> void:
	pass


## 一个逻辑帧：回合流程 + world.step + 表现。联机子类只在双方按键齐了时调用。
func _sim_tick(dt: float) -> void:
	phase_ms += dt
	total_ms += dt
	match phase:
		"intro":
			var pre := ROUND_TITLE_MS if rounds_to_win > 1 else 0.0
			banner = "round" if phase_ms < pre else ""
			countdown_ms = phase_ms - pre if phase_ms >= pre else -1.0
			if mode == "training":
				banner = "practice" if phase_ms < 1200.0 else ""
				countdown_ms = -1.0
			_feed_inputs(true)
			_tick_ai(dt, true)
			world.step(dt)
			if (mode == "training" and phase_ms >= 1200.0) or (mode != "training" and countdown_ms >= start_at_ms):
				phase = "fight"
				banner = ""
				Sfx.play("fight")
		"fight":
			if countdown_ms >= 0.0:   # “开始!!!”继续播完淡出
				countdown_ms += dt
				if countdown_ms > start_total_ms:
					countdown_ms = -1.0
			_feed_inputs(false)
			_dummy(dt)
			_tick_ai(dt, false)
			world.step(dt)
			if mode != "training":
				timer_ms = maxf(0.0, timer_ms - dt)
				_check_round_end()
			else:
				_training_regen(dt)
		"ko", "timeup":
			if phase == "timeup" and phase_ms >= float(rules.get("ko_slow_ms", 1200)) + 1000.0:
				banner = "result"   # “时间到!!”1 秒后换成胜负字
			_feed_inputs(true)
			_tick_ai(dt, true)
			var slow := phase == "ko" and phase_ms < float(rules.get("ko_slow_ms", 1200))
			_ko_step(dt, slow)
			if phase_ms >= float(rules.get("ko_slow_ms", 1200)) + float(rules.get("round_end_ms", 2500)):
				_round_over()
				return
	_play_frame_sounds()
	_update_hp_late(dt)
	_update_camera(false)


func _check_round_end() -> void:
	var dead := [players[0].hp <= 0.0, players[1].hp <= 0.0]
	if dead[0] or dead[1] or timer_ms <= 0.0:
		countdown_ms = -1.0   # 回合结束：收起还在淡出的“开始!!!”
	if dead[0] or dead[1]:
		winner = -1 if dead[0] and dead[1] else (1 if dead[0] else 0)
		phase = "ko"
		phase_ms = 0.0
		banner = "result"   # 原版没有“K.O.”字样：直接弹胜负美术字
		banner_sub = ""
		Sfx.play("ko")
		shake(10.0)
	elif timer_ms <= 0.0:
		var r0: float = players[0].hp / players[0].hp_max
		var r1: float = players[1].hp / players[1].hp_max
		winner = -1 if is_equal_approx(r0, r1) else (0 if r0 > r1 else 1)
		phase = "timeup"
		phase_ms = float(rules.get("ko_slow_ms", 1200))
		banner = "timeup"
		banner_sub = ""


func _round_over() -> void:
	if winner >= 0:
		wins[winner] += 1
	var done: bool = rounds_to_win <= 1 or (winner >= 0 and wins[winner] >= rounds_to_win)
	if not done:
		if winner >= 0:
			round_no += 1
		start_round()
		return
	Game.last_result = {"winner": winner, "mode": mode, "p1": cfg["p1"], "p2": cfg["p2"],
		"wins": wins.duplicate(), "time": total_ms / 1000.0, "damage": dealt.duplicate()}
	Game.last_result["ladder"] = Records.on_match_end(Game.last_result)   # 战绩 / 段位（练习场不会走到这里）
	Game.goto("result")


# ================================================================== AI
func _make_ai() -> void:
	ais = [null, null]
	var diff := ""
	if mode in ["pve", "ladder"]:   # 闯关 = 人机对战，对手由段位生成
		diff = String(cfg.get("difficulty", "skilled"))
	elif mode == "training" and DUMMY_AI.has(dummy_mode):
		diff = DUMMY_AI[dummy_mode]
	if diff != "" and (Data.difficulty.has(diff) or diff.is_valid_float()):   # 闯关给连续难度（如 "1.35"），在三档间插值
		ais[1] = AiController.create(players[1], players[0], AiController.params_for(Data.difficulty, diff), 0, Res.path("pvf"))


func _tick_ai(dt: float, lock: bool) -> void:
	for a in ais:
		if a == null:
			continue
		if lock:
			a.release_all()
		else:
			a.tick(dt)


# ================================================================== 输入
## 物理按键 → DnfInput（与 AI 同一入口）。lock 时松开所有键。
func _feed_inputs(lock: bool) -> void:
	for i in 2:
		var srcs: Array = player_sources[i]
		if srcs.is_empty():
			continue
		var c: DnfCharacter = players[i]
		var st: Dictionary = {"x": 0, "y": 0, "held": {}} if lock else Inputs.read(srcs)
		var held: Dictionary = st["held"]
		c.inp.set_key(DnfInput.Key.LEFT, st["x"] < 0)
		c.inp.set_key(DnfInput.Key.RIGHT, st["x"] > 0)
		c.inp.set_key(DnfInput.Key.UP, st["y"] < 0)
		c.inp.set_key(DnfInput.Key.DOWN, st["y"] > 0)
		c.inp.set_key(DnfInput.Key.ATTACK, held.has("atk"))
		c.inp.set_key(DnfInput.Key.JUMP, held.has("jump"))
		c.inp.set_key(DnfInput.Key.SKILL, held.has("special"))
		c.inp.set_key(DnfInput.Key.BUFF, held.has("awk"))
		var prev: Dictionary = _slot_prev[i]
		for k in mini(slots[i].size(), slot_count(i)):
			var name := "s%d" % (k + 1)
			var now := held.has(name)
			if now and not prev.get(name, false):
				var s: DnfSkill = c.skill(slots[i][k])
				if s != null:
					c.inp.cast_slot(s.id)
			prev[name] = now


func slot_count(i: int) -> int:
	return 6 if mode == "pvp" else 12


## 快捷栏第 k 格的键盘键码（HUD 键名角标用）；没有键盘键位时返回 0。
func slot_keycode(i: int, k: int) -> int:
	for src in player_sources[i]:
		if String(src).begins_with("kb_"):
			var codes: Array = Settings.binds.get(String(src).substr(3), {}).get("s%d" % (k + 1), [])
			if not codes.is_empty():
				return int(codes[0])
	return 0


func slot_key_name(i: int, k: int) -> String:
	for src in player_sources[i]:
		if String(src).begins_with("kb_"):
			var codes: Array = Settings.binds.get(String(src).substr(3), {}).get("s%d" % (k + 1), [])
			if not codes.is_empty():
				return OS.get_keycode_string(int(codes[0]))
	return ""


func player_label(i: int) -> String:
	if i == 0:
		return "P1"
	if mode == "pvp":
		return "P2"
	if mode == "training":
		return "木桩"
	return "CPU·" + AiController.label_for(Data.difficulty, String(cfg.get("difficulty", "")))


# ================================================================== 暂停
func _handle_pause() -> void:
	var start := Input.is_physical_key_pressed(KEY_ESCAPE)
	for i in 2:
		if not player_sources[i].is_empty() and Inputs.read(player_sources[i])["held"].has("start"):
			start = true
			if not paused:
				pause_owner = i
	var edge := start and not _start_prev
	_start_prev = start
	if not paused:
		if edge:
			paused = true
			pause_idx = 0
			pause_page = ""
			_unpause_on_release = false
			Inputs.flush_menu()
			Sfx.play("ui_ok")
		return
	# Esc 同时是菜单“返回”键：暂停键按住期间不处理菜单，暂停中按下的暂停键在松开时才生效，
	# 否则同一次按键会马上取消暂停。
	if edge:
		_unpause_on_release = true
	if start:
		return
	if _unpause_on_release:
		_unpause_on_release = false
		if pause_page == "movelist":
			pause_page = ""
		else:
			paused = false
		return
	if pause_page == "movelist":
		if pause_movelist == null or pause_movelist.handle_input() == "close":
			pause_page = ""
		return
	var items := pause_items()
	if Inputs.menu("up"):
		pause_idx = (pause_idx - 1 + items.size()) % items.size(); Sfx.play("ui_move")
	if Inputs.menu("down"):
		pause_idx = (pause_idx + 1) % items.size(); Sfx.play("ui_move")
	if Inputs.menu("back"):
		paused = false
	elif Inputs.menu("ok"):
		Sfx.play("ui_ok")
		match items[pause_idx]:
			"继续":
				paused = false
			"重新开始":
				paused = false
				wins = [0, 0]
				round_no = 1
				total_ms = 0.0
				start_round()
			"出招表":
				pause_page = "movelist"
				pause_movelist = MovelistView.new(players[pause_owner].cid)
			"返回主菜单":
				Game.goto("menu")
			"认输退出":   # 闯关：按负一场结算后进结算界面
				paused = false
				winner = 1
				wins[1] += 1
				Game.last_result = {"winner": 1, "mode": mode, "p1": cfg["p1"], "p2": cfg["p2"],
					"wins": wins.duplicate(), "time": total_ms / 1000.0, "damage": dealt.duplicate(), "forfeit": true}
				Game.last_result["ladder"] = Records.on_match_end(Game.last_result)
				Game.goto("result")
			_:   # 子类（死亡之塔）的额外菜单项
				_pause_action(items[pause_idx])


## KO 慢动作期间的世界推进（本地：dt × 0.3；联机子类改为固定节拍，双方逐位一致）。
func _ko_step(dt: float, slow: bool) -> void:
	world.step(dt * (0.3 if slow else 1.0))


## 子类处理自己的暂停菜单项。
func _pause_action(_item: String) -> void:
	pass


func pause_items() -> Array:
	if mode == "ladder":   # 闯关不能重开（否则可逃避败场），退出即认输
		return ["继续", "出招表", "认输退出"]
	return ["继续", "重新开始", "出招表", "返回主菜单"]


## 物理 / 时序常量（data/config/physics.json → DnfConst）。
func _load_physics() -> Array:
	var d = Data.load_json("res://data/config/physics.json")
	return DnfConst.apply(d) if d is Dictionary else []


# ================================================================== 练习场
func _training_keys() -> void:
	for k in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7]:
		var now := Input.is_physical_key_pressed(k)
		if now and not _fkeys_prev.get(k, false):
			match k:
				KEY_F1:
					wview.show_boxes = not wview.show_boxes
				KEY_F2:
					training_pause = not training_pause
				KEY_F3:
					training_pause = true
					step_once = true
				KEY_F4:
					start_round()
					phase = "fight"
				KEY_F5:
					dummy_mode = (dummy_mode + 1) % DUMMY_NAMES.size()
					for key in [DnfInput.Key.LEFT, DnfInput.Key.RIGHT, DnfInput.Key.UP, DnfInput.Key.DOWN,
							DnfInput.Key.JUMP, DnfInput.Key.ATTACK, DnfInput.Key.SKILL, DnfInput.Key.BUFF]:
						players[1].inp.set_key(key, false)
					_make_ai()
				KEY_F7:
					var n := _load_physics().size()
					fx.spawn("text", Vector2(players[0].pos.x, players[0].pos.y - 160.0), Color("#9fe0ff"), "已重载 physics.json（%d 项）" % n)
				KEY_F6:
					for c in players:
						c.hp = c.hp_max
						c.mp = c.mp_max
						for s in c.skills.values():
							s.cooldown_ms = 0.0
		_fkeys_prev[k] = now


## 木桩（练习场；人机对战在 M5 接 AI 之前也用它）。
func _dummy(dt: float) -> void:
	if not player_sources[1].is_empty() or ais[1] != null:
		return
	var d: DnfCharacter = players[1]
	_dummy_ms += dt
	match dummy_mode:
		1:
			d.inp.set_key(DnfInput.Key.JUMP, d.is_controllable() and fmod(_dummy_ms, 1500.0) < 100.0)
		2:
			var right := fmod(_dummy_ms, 2400.0) < 1200.0
			d.inp.set_key(DnfInput.Key.RIGHT, right)
			d.inp.set_key(DnfInput.Key.LEFT, not right)


## 练习场：连击结束后 0.8 秒回满木桩 HP；双方 HP 不会归零。
func _training_regen(dt: float) -> void:
	for c in players:
		c.hp = maxf(c.hp, 1.0)
	var d: DnfCharacter = players[1]
	if d.is_controllable() and not world.combo.has(d.get_instance_id()):
		_dummy_idle_ms += dt
		if _dummy_idle_ms > 800.0:
			d.hp = d.hp_max
	else:
		_dummy_idle_ms = 0.0


# ================================================================== 表现
func _on_damaged(attacker, info: DnfAttackInfo, dmg: int, target: DnfCharacter) -> void:
	var p := Vector2(target.pos.x, target.pos.y - target.pos.z - 110.0)
	var big := dmg >= target.hp_max * 0.05
	if attacker is DnfSummon and attacker.owner_char != null and is_instance_valid(attacker.owner_char):   # 召唤体造成的伤害记在主人名下
		attacker = attacker.owner_char
	if attacker in players:
		dealt[players.find(attacker)] += dmg
	fx.spawn("number", p, Color("#ffffff") if attacker == players[0] else Color("#ffd0d0"), str(dmg), big)
	_hit_effect(info, target, attacker, big)
	if info.hit_wav != "":
		Sfx.play_dnf(info.hit_wav)
	else:
		Sfx.play("hit_heavy" if big else "hit")
	if big:
		shake(4.0)


## 受击特效：命中类型（武器 / 攻击自身 [hit info]，见 DnfWorld._with_weapon_hit）为斩击时播原版 slashsmall/large（出血再叠 splashblood），
## 打击时播 knocksmall/large；没有命中类型的攻击（魔法等）仍用通用火花。三种斩痕按连击数轮换（不用随机，保持确定性）。
const HIT_FX := "common/hiteffect/animation/"
var _hit_fx_n := 0


func _hit_effect(info: DnfAttackInfo, target: DnfCharacter, attacker, big: bool) -> void:
	var hf: Dictionary = info.extra.get("hit_fx", {}) if info != null else {}
	var at := Vector3(target.pos.x, target.pos.y, target.pos.z + 70.0)
	var face: int = -target.facing
	match String(hf.get("type", "")):
		"cut":
			_hit_fx_n = (_hit_fx_n + 1) % 3
			world.play_fx(HIT_FX + ("slashlarge%d.ani" if big else "slashsmall%d.ani") % (_hit_fx_n + 1), at, face)
			if bool(hf.get("blood", false)):
				world.play_fx(HIT_FX + ("splashbloodlarge.ani" if big else "splashbloodsmall%d.ani" % (_hit_fx_n + 1)), at, face)
		"blow":
			world.play_fx(HIT_FX + ("knocklarge.ani" if big else "knocksmall.ani"), at, face)
		_:
			fx.spawn("hit", Vector2(target.pos.x, target.pos.y - target.pos.z - 60.0), Color("#ffe8a0"))


## 暴击 / 破招 / 背击提示：原版文字图（common/etc/combo 第 84~86 帧），多个时竖着排；格挡没有文字图，用文字。
func _on_hit_resolved(hit: Dictionary) -> void:
	var t: DnfCharacter = hit["target"]
	var p := Vector2(t.pos.x + 30.0, t.pos.y - t.pos.z - 130.0)
	if hit.get("miss", false):   # MISS（DnfWorld.roll_miss）：原版客户端没有 MISS 文字图（combo / digit 图集里都没有），用文字
		fx.spawn("text", p, Color("#e0e0e0"), "MISS")
		return
	if hit.get("guard", false) or hit["blocked"]:
		fx.spawn("text", p, Color("#9fe0ff"), "格挡")
		p.y -= 20.0
	for k in [["counter", 85], ["back", 86], ["crit", 84]]:
		if hit[k[0]]:
			fx.spawn("img", p, Color.WHITE, str(k[1]))
			p.y -= 20.0


## 地图物件事件：原版音效（obj [string data] 里的音效 ID：草丛 1 = GRASS_HASH 破碎；财宝箱 4 = WOOD_HIT 受击、5 = BOX_BREAK 破碎），
## 妖精拾取时在拾取者头顶显示原版提示字（[string data] 第 9~11 个，如“迅速 Lv.25”）。
func _on_map_fx(kind: String, obj, extra: Dictionary) -> void:
	var sd: Array = obj.data.get("string_data", []) if obj != null else []
	match kind:
		"hit":
			var snd = sd[4] if sd.size() > 4 else ""
			if snd is String and snd != "":
				Sfx.play_dnf(snd)
			else:
				Sfx.play("hit")
		"break":
			var brk = sd[5] if sd.size() > 5 else (sd[1] if sd.size() > 1 else "")
			if brk is String and brk != "":
				Sfx.play_dnf(brk)
		"fairy":
			var t = extra.get("target")
			if t != null and String(extra.get("label", "")) != "":
				fx.spawn("text", Vector2(t.pos.x, t.pos.y - t.pos.z - 150.0), Color("#9fffb0"), String(extra["label"]))


## 动作帧上的原版音效（[PLAY SOUND]）：角色和投射物进入新帧时播放。
func _play_frame_sounds() -> void:
	for e in world.chars + world.objects:
		var a: DnfAni = e.ani
		if a == null:
			continue
		var id: int = e.get_instance_id()
		var prev = _sound_track.get(id)
		if prev == null or prev[0] != a or prev[1] != a.index:
			_sound_track[id] = [a, a.index]
			var s := a.sound()
			if s != "":
				Sfx.play_dnf(s)


func _update_hp_late(dt: float) -> void:
	for i in 2:
		var c: DnfCharacter = players[i]
		var hp := c.hp / maxf(1.0, c.hp_max)
		if hp >= hp_late[i] or not world.combo.has(c.get_instance_id()):
			hp_late[i] = move_toward(hp_late[i], hp, dt / 1000.0 * 0.6)


func shake(v: float) -> void:
	shake_amt = maxf(shake_amt, v)


## 技能震屏（DnfWorld.request_shake）：原版强度 1~5 × SHAKE_PX_PER_LEVEL 像素，持续 ms 内保持幅度，结束后按原衰减收尾。
const SHAKE_PX_PER_LEVEL := 2.0   # 估：原版强度 5 ≈ 10px（与 KO 震屏同级）
var _shake_hold_px := 0.0
var _shake_hold_ms := 0.0


func shake_for(level: float, ms: float) -> void:
	_shake_hold_px = maxf(_shake_hold_px, level * SHAKE_PX_PER_LEVEL)
	_shake_hold_ms = maxf(_shake_hold_ms, ms)


func _update_camera(snap: bool) -> void:
	# 原版：镜头只跟随自己的角色（P1），对手可以出屏（地图可走宽 1120~1792，均大于一屏 800）。
	# 本地双人同屏也按原版跟 P1（用户 2026-12-12 确认“严格按原版”）。
	var r: Rect2 = world.stage_rect
	var me: DnfCharacter = players[view_idx]
	var lo := 0.0 if map != null else r.position.x - 100.0
	var hi := maxf(lo, map.width - 800.0) if map != null else r.end.x - 700.0
	var target := clampf(me.pos.x - 400.0, lo, hi)
	cam_x = target if snap else lerpf(cam_x, target, 0.12)
	if map != null:
		var mid_y: float = me.pos.y
		var max_y := maxf(0.0, r.end.y + stage_y - CAM_BOTTOM)
		var ty := clampf(mid_y + stage_y - CAM_FOCUS_Y, 0.0, max_y)
		cam_y = ty if snap else lerpf(cam_y, ty, 0.08)
	var off := Vector2.ZERO
	if _shake_hold_ms > 0.0:
		_shake_hold_ms -= get_process_delta_time() * 1000.0
		shake_amt = maxf(shake_amt, _shake_hold_px)
		if _shake_hold_ms <= 0.0:
			_shake_hold_px = 0.0
	if shake_amt > 0.1:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake_amt
		shake_amt *= 0.85
	position = off.round()                       # 震屏：整体偏移（HUD 在 CanvasLayer 上不受影响）
	world.position = Vector2(-roundf(cam_x), roundf(stage_y - cam_y))
	if map_view != null:
		map_view.set_camera(cam_x, cam_y)
	queue_redraw()


## 地图加载失败时画占位场景（地面 + 纵深网格）。
func _draw() -> void:
	if map != null or world == null:   # 有地图时什么都不画（清屏色为黑；地图图层的 z 比本节点低，画了会被盖住）
		return
	draw_rect(Rect2(0, 0, 800, stage_y - 40), Color("#26324a"))
	draw_rect(Rect2(0, stage_y - 40, 800, 640 - stage_y), Color("#4a4a3e"))
	var r: Rect2 = world.stage_rect
	var ox := world.position.x
	draw_rect(Rect2(ox + r.position.x, stage_y + r.position.y, r.size.x, r.size.y), Color("#5a5a4a"))
	var x := r.position.x
	while x <= r.end.x:
		draw_line(Vector2(ox + x, stage_y + r.position.y), Vector2(ox + x, stage_y + r.end.y), Color(1, 1, 1, 0.08))
		x += 100.0
