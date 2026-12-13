extends SceneTree
## 开发用：逐帧记录位置跳变（单帧位移 > 阈值），定位“闪现”。
##   godot --headless --path game -s res://tests/jump_probe.gd -- <P1职业> <P2职业> <P2难度> [秒=120] [阈值px=20]

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var c1: String = a[0] if a.size() > 0 else "swordman_weaponmaster"
	var c2: String = a[1] if a.size() > 1 else "fighter_striker"
	var d2: String = a[2] if a.size() > 2 else "master"
	var secs: float = float(a[3]) if a.size() > 3 else 120.0
	var thr: float = float(a[4]) if a.size() > 4 else 20.0
	var diff = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/difficulty.json"))
	var maps_root := ProjectSettings.globalize_path("res://assets_gen/pvf")
	var map := DnfMap.load_map(maps_root, "map/bwanga/bwanga_pvp.map")
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 7
	root.add_child(w)
	w.set_physics_process(false)
	w.set_map(map)
	var p := w.add_character(c1, 0, Vector3(map.starts[0].x, map.starts[0].y, 0), 1)
	var b := w.add_character(c2, 1, Vector3(map.starts[1].x, map.starts[1].y, 0), -1)
	var ai1 := AiController.create(p, b, diff["master"], 3, maps_root)
	var ai2 := AiController.create(b, p, diff[d2], 4, maps_root)
	var t := 0.0
	var prev := [p.pos, b.pos]
	var counts := {}
	while t < secs * 1000.0:
		ai1.tick(DnfConst.TICK_MS)
		ai2.tick(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		var cs := [p, b]
		for i in 2:
			var c: DnfCharacter = cs[i]
			var d: Vector3 = c.pos - prev[i]
			if Vector2(d.x, d.y).length() > thr or absf(d.z) > thr:
				var sk: String = c.cur_skill.key if c.cur_skill != null else "-"
				var key: String = "%s %s %s %s" % [c.cid.get_slice("_", 1), c.state_name(), sk, c.ani_rel]
				counts[key] = counts.get(key, 0) + 1
				if counts[key] <= 3:
					print("t=%.2f %s d=(%.0f,%.0f,%.0f) pos=(%.0f,%.0f,%.0f) grabbed=%s" % [t / 1000.0, key, d.x, d.y, d.z, c.pos.x, c.pos.y, c.pos.z, c.grabbed_by != null])
			prev[i] = c.pos
		if p.hp <= 0.0 or b.hp <= 0.0:
			p.hp = p.hp_max; b.hp = b.hp_max
	print("汇总：")
	for k in counts:
		print("  %4d  %s" % [counts[k], k])
	quit()
