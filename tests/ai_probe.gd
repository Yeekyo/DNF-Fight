extends SceneTree
## AI 对战统计（开发用，headless，不经过界面）：
##   godot --headless --path game -s res://tests/ai_probe.gd -- <P1难度> <P2难度> [局数=12] [职业1 职业2 | all]
## 每局 180 秒（超时按剩余 HP%），双方位置在雪山修炼场的出生点；输出胜率、平均剩余 HP、平均用时。

var maps_root := ""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var d1: String = a[0] if a.size() > 0 else "master"
	var d2: String = a[1] if a.size() > 1 else "skilled"
	var n: int = int(a[2]) if a.size() > 2 else 12
	var pairs: Array = []
	var classes := ["swordman_weaponmaster", "fighter_striker", "gunner_ranger", "mage_elementalist"]
	if a.size() > 4:
		pairs = [[a[3], a[4]]]
	else:
		for c1 in classes:
			for c2 in classes:
				pairs.append([c1, c2])
	var diff = JSON.parse_string(FileAccess.get_file_as_string("res://data/ai/difficulty.json"))
	maps_root = ProjectSettings.globalize_path("res://assets_gen/pvf")
	var map := DnfMap.load_map(maps_root, "map/bwanga/bwanga_pvp.map")
	var wins := [0, 0, 0]
	var total := 0
	var t_sum := 0.0
	var per := {}
	for pr in pairs:
		for i in n:
			var r := _match(pr[0], pr[1], diff[d1], diff[d2], map, 1000 + i + total * 7)
			wins[r["winner"] + 1 if r["winner"] >= 0 else 0] += 1
			t_sum += r["t"]
			total += 1
			var key := "%s vs %s" % [pr[0].get_slice("_", 0), pr[1].get_slice("_", 0)]
			if not per.has(key):
				per[key] = [0, 0]
			per[key][0] += 1 if r["winner"] == 0 else 0
			per[key][1] += 1
	for k in per:
		print("  %-20s P1 胜 %d/%d" % [k, per[k][0], per[k][1]])
	print("AI PROBE %s(P1) vs %s(P2): P1 胜 %d  P2 胜 %d  平 %d  （%d 局，平均 %.0f 秒）  P1 胜率 %.0f%%" % [
		d1, d2, wins[1], wins[2], wins[0], total, t_sum / maxf(1, total) / 1000.0, 100.0 * wins[1] / maxf(1, total)])
	quit()


func _match(c1: String, c2: String, p1: Dictionary, p2: Dictionary, map: DnfMap, seed_v: int) -> Dictionary:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = seed_v
	root.add_child(w)
	w.set_physics_process(false)
	w.set_map(map)
	var a := w.add_character(c1, 0, Vector3(map.starts[0].x, map.starts[0].y, 0), 1)
	var b := w.add_character(c2, 1, Vector3(map.starts[1].x, map.starts[1].y, 0), -1)
	var ai1 := AiController.create(a, b, p1, seed_v, maps_root)
	var ai2 := AiController.create(b, a, p2, seed_v + 1, maps_root)
	var t := 0.0
	var winner := -1
	while t < 180000.0:
		ai1.tick(DnfConst.TICK_MS)
		ai2.tick(DnfConst.TICK_MS)
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if a.hp <= 0.0 or b.hp <= 0.0:
			winner = -1 if a.hp <= 0.0 and b.hp <= 0.0 else (1 if a.hp <= 0.0 else 0)
			break
	if winner < 0 and a.hp > 0.0 and b.hp > 0.0:
		var r1 := a.hp / a.hp_max
		var r2 := b.hp / b.hp_max
		winner = -1 if is_equal_approx(r1, r2) else (0 if r1 > r2 else 1)
	w.free()
	return {"winner": winner, "t": t}
