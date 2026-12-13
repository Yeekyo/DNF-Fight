extends SceneTree
## 调试探针：godot --headless --path game -s res://tests/dnf/probe_dnf.gd -- <职业id>
func _initialize() -> void:
	var cid: String = OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "swordman_weaponmaster"
	var w := DnfWorld.new()
	w.draw_debug = false
	root.add_child(w)
	var p1 := w.add_character(cid, 0, Vector3(500, 90, 0), 1)
	var p2 := w.add_character(cid, 1, Vector3(560, 90, 0), -1)
	w.log_hits = true
	p1.inp.tap(DnfInput.Key.ATTACK)
	for i in 60:
		w.step(DnfConst.TICK_MS)
		print("%d %s %s f=%d atk=%s cur=%s boxes=%s p2=%s" % [i, p1.state_name(), p1.ani_rel, p1.ani.index, p1.ani.atk_boxes(), p1.cur_atk != null, p1.world_atk_boxes(), p2.world_dmg_boxes()])
		if i == 30:
			p1.inp.tap(DnfInput.Key.JUMP)
	print(w.hit_log)
	quit()
