extends SceneTree
## AI 招式时序（开发工具）：godot --headless --path game -s res://tests/dnf/ai_timing.gd -- [职业id ...]（不给 = 全部有画像的职业）
## 在已有技能画像 data/ai/skills/<职业>.json 上补充每招的时序字段（对远处木桩空放一次实测，不改命中表）：
##   t_start   起手：按键到第一帧攻击框出现（自身攻击框或自己生成的物件攻击框），ms；没有攻击框 = -1
##   armor_ms  从按键起连续霸体 / 无敌的时长（覆盖起手 = 起手阶段不会被打断），ms
##   body_end  自身最后一帧攻击框结束的时刻（只有物件攻击框时 = t_start）
##   rec       收招破绽 = dur − body_end（攻击框结束到能再行动）
##   disp      起手期间的横向位移（向前为正），px；disp_total 整招位移
## AiExpert 用它判断“这招起手期间会不会被对手打断”（出招规则 b / c）。技能数据或内核改了之后，先跑 ai_profile.gd 再跑本工具。

const MAX_MS := 3500.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var cids: Array = args
	if cids.is_empty():
		for f in DirAccess.get_files_at("res://data/ai/skills"):
			if f.ends_with(".json"):
				cids.append(f.get_basename())
	for cid in cids:
		_class(cid)
	quit()


func _class(cid: String) -> void:
	var path := "res://data/ai/skills/%s.json" % cid
	var prof = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not prof is Dictionary:
		return
	print("== ", cid)
	for key in prof:
		var e = prof[key]
		if not e is Dictionary:
			continue
		var r := _sim(cid, String(key))
		if r.is_empty():
			continue
		e.merge(r, true)
		print("  %-22s 起手 %4d  霸体/无敌 %4d  收招 %4d  位移 %4d" % [key, int(r["t_start"]), int(r["armor_ms"]), int(r["rec"]), int(r["disp"])])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(prof, " ", false))
	f.close()


func _sim(cid: String, key: String) -> Dictionary:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 7
	w.stage_rect = Rect2(-4000, -500, 9000, 1500)
	root.add_child(w)
	var me := w.add_character(cid, 0, Vector3(1000, 200, 0), 1)
	w.add_character("swordman_weaponmaster", 1, Vector3(3500, 200, 0), -1)
	for s in me.skills.values():
		s.cooldown_ms = 0.0
	var x0 := me.pos.x
	var ok := false
	match key:
		"_attack":
			me.inp.tap(DnfInput.Key.ATTACK)
			ok = true
		"_dashattack":
			me.to_state(DnfCharacter.State.DASH)
			me.start_dash_attack()
			ok = true
		_:
			ok = me.has_skill(key) and me.cast(key, true)
	if not ok:
		w.free()
		return {}
	var t := 0.0
	var t_start := -1.0
	var armor_ms := 0.0
	var armored := true
	var body_end := -1.0
	var disp := 0.0
	var dur := MAX_MS
	while t < MAX_MS:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if armored and (me.is_super_armor() or me.is_invincible()):
			armor_ms = t
		else:
			armored = false
		var body := not me.world_atk_boxes().is_empty()
		var obj := false
		for o in w.objects:
			if o.owner_char == me and not o.world_atk_boxes().is_empty():
				obj = true
				break
		if body:
			body_end = t
		if t_start < 0.0 and (body or obj):
			t_start = t
			disp = (me.pos.x - x0) * me.facing
		if me.is_controllable():
			dur = t
			break
	if body_end < 0.0:
		body_end = maxf(t_start, 0.0)
	var r := {"t_start": t_start, "armor_ms": armor_ms, "body_end": body_end, "rec": maxf(0.0, dur - body_end),
		"disp": disp, "disp_total": (me.pos.x - x0) * me.facing}
	w.free()
	return r
