extends SceneTree
## APC 调试（开发用）：godot --headless --path game -s res://tests/apc_debug.gd -- <职业> [秒数]
## 熟练档（APC）对站桩，统计决策结果、按键流、放出的技能、命中次数。

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var cid: String = a[0] if a.size() > 0 else "gunner_ranger"
	var secs := float(a[1]) if a.size() > 1 else 30.0
	var diff = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/difficulty.json"))
	var root_p := ProjectSettings.globalize_path("res://assets_gen/pvf")
	var map := DnfMap.load_map(root_p, "map/bwanga/bwanga_pvp.map")
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	w.set_physics_process(false)
	w.set_map(map)
	var me := w.add_character(cid, 0, Vector3(map.starts[0].x, map.starts[0].y, 0), 1)
	var foe := w.add_character("swordman_weaponmaster", 1, Vector3(map.starts[1].x, map.starts[1].y, 0), -1)
	var ai := AiController.create(me, foe, diff["skilled"], 5, root_p)
	var foe_ai := AiController.create(foe, me, diff["beginner"], 6, root_p)
	var stats := {"think": 0, "action": {}, "dest": {}, "move": {}, "skills": {}, "hits": 0}
	me.skill_started.connect(func(s): stats["skills"][s.key] = int(stats["skills"].get(s.key, 0)) + 1)
	me.hit_landed.connect(func(_t, _i, _d): stats["hits"] += 1)
	var r = ai.apc
	print("quick=", r.quick, " streams=", r.stream_list, " keep=", r.keep_distance, " term=", r.think_term, " patterns=", r.patterns)
	var t := 0.0
	var next := 0.0
	while t < secs * 1000.0:
		if t >= next:
			next = t + 500.0
			var act = r._run("action")
			var de = r._run("dest")
			var mv = r._run("move")
			stats["action"][str(act)] = int(stats["action"].get(str(act), 0)) + 1
			stats["dest"][str(de)] = int(stats["dest"].get(str(de), 0)) + 1
			stats["move"][str(mv)] = int(stats["move"].get(str(mv), 0)) + 1
		ai.tick(DnfConst.TICK_MS)
		foe_ai.tick(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if me.hp <= 0 or foe.hp <= 0:
			break
	print("t=%.1fs  me hp %.0f%%  foe hp %.0f%%  dist %.0f" % [t / 1000.0, me.hp / me.hp_max * 100, foe.hp / foe.hp_max * 100, absf(me.pos.x - foe.pos.x)])
	print(stats)
	quit()
