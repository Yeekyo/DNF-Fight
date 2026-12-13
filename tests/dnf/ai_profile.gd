extends SceneTree
## AI 技能画像（开发工具）：godot --headless --path game -s res://tests/dnf/ai_profile.gd -- [职业id ...]
## 每个主动技能（和普攻 / 跑攻）对木桩实测：不同横向距离 dx、纵深差 dy 能否命中，首次命中时间，
## 能否挑空 / 击倒，能否打中空中目标，伤害。输出 res://data/ai/skills/<职业>.json，供 ai_controller 查表。
## 技能数据或内核改了之后重新运行。

const CLASSES := ["swordman_weaponmaster", "fighter_striker", "gunner_ranger", "mage_elementalist"]
const DXS := [0, 30, 60, 90, 120, 160, 200, 250, 300, 360, 430, 520, 620]
const DYS := [0, 12, 24, 40]
const MAX_MS := 3500.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for cid in (args if not args.is_empty() else CLASSES):
		_profile_class(cid)
	quit()


func _world(cid: String, dx: float, dy: float, target_air := false) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	w.rng.seed = 7
	w.stage_rect = Rect2(-2000, -500, 6000, 1500)
	root.add_child(w)
	w.add_character(cid, 0, Vector3(1000, 200, 0), 1)
	var t := w.add_character("swordman_weaponmaster", 1, Vector3(1000 + dx, 200 + dy, 0), -1)
	for s in w.chars[0].skills.values():
		s.cooldown_ms = 0.0
	if target_air:
		t.state = DnfCharacter.State.AIR
		t.pos.z = 90.0
		t.vel.z = 120.0
		t.gravity_scale = 0.35  # 估：让目标在空中停留足够久，测“能否打到空中目标”
		t.play_air_motion()
	return w


## 释放并跑到技能结束；返回 {hit, t_hit, launch, down, dmg, dur}
func _sim(cid: String, key: String, dx: float, dy: float, air := false) -> Dictionary:
	var w := _world(cid, dx, dy, air)
	var me: DnfCharacter = w.chars[0]
	var tg: DnfCharacter = w.chars[1]
	var hp0 := tg.hp
	var t_hit := -1.0
	var launch := false
	var down := false
	var t := 0.0
	var started := false
	match key:
		"_attack":
			me.inp.tap(DnfInput.Key.ATTACK)
			started = true
		"_dashattack":
			me.to_state(DnfCharacter.State.DASH)
			me.start_dash_attack()
			started = true
		_:
			if me.has_skill(key) and me.skill(key).has_method("smoke_prepare"):
				me.skill(key).smoke_prepare(tg)
			started = me.cast(key, true)
	if not started:
		w.free()
		return {}
	var ended_ms := MAX_MS
	while t < MAX_MS:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS
		if t_hit < 0.0 and tg.hp < hp0:
			t_hit = t
		if tg.hp < hp0:
			if tg.is_airborne() and not air:
				launch = true
			if tg.state == DnfCharacter.State.DOWN:
				down = true
		if me.is_controllable() and ended_ms == MAX_MS:
			ended_ms = t
		if me.is_controllable() and t > ended_ms + 600.0:
			break
	var r := {"hit": t_hit >= 0.0, "t_hit": t_hit, "launch": launch, "down": down, "dmg": int(hp0 - tg.hp), "dur": ended_ms}
	w.free()
	return r


func _profile_class(cid: String) -> void:
	print("== ", cid)
	var w := _world(cid, 100, 0)
	var me: DnfCharacter = w.chars[0]
	var keys: Array = ["_attack", "_dashattack"]
	for s in me._cmd_skills:
		keys.append(s.key)
	var meta := {}
	for s in me.skills.values():
		meta[s.key] = {"id": s.id, "cd": s.cool_ms(), "mp": s.mp_cost(), "name": s.data.get("name", s.key),
			"awakening": bool(s.data.get("awakening", false)), "states": s.usable_states.map(func(x): return DnfCharacter.State.keys()[x])}
	w.free()
	var out := {}
	for key in keys:
		var hits := []
		var best := {}
		for dy in DYS:
			for dx in DXS:
				var r := _sim(cid, key, dx, dy)
				if r.is_empty():
					continue
				if r["hit"]:
					hits.append([dx, dy, r["t_hit"]])
					if best.is_empty() or r["dmg"] > best["dmg"]:
						best = r
		var air_hit := false
		if not hits.is_empty():
			for h in hits:
				if h[1] == 0:
					var ra := _sim(cid, key, h[0], 0, true)
					if ra.get("hit", false):
						air_hit = true
						break
		var e := {"hits": hits, "air": air_hit, "launch": best.get("launch", false), "down": best.get("down", false),
			"dmg": best.get("dmg", 0), "dur": best.get("dur", 0.0), "buff": hits.is_empty()}
		if not hits.is_empty():
			var dxs := hits.map(func(h): return h[0])
			var dys := hits.map(func(h): return h[1])
			var ts := hits.map(func(h): return h[2])
			e["dx_min"] = dxs.min()
			e["dx_max"] = dxs.max()
			e["dy_max"] = dys.max()
			e["t_hit"] = ts.min()
		e.merge(meta.get(key, {"id": 0, "cd": 0.0, "mp": 0.0, "name": key, "awakening": false, "states": []}))
		out[key] = e
		print("  %-20s %s" % [key, "增益/无伤" if e["buff"] else "dx %d~%d dy≤%d 命中 %dms%s%s%s 伤害 %d" % [
			e["dx_min"], e["dx_max"], e["dy_max"], int(e["t_hit"]), " 挑空" if e["launch"] else "", " 击倒" if e["down"] else "",
			" 打空中" if e["air"] else "", e["dmg"]]])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/ai/skills"))
	var f := FileAccess.open("res://data/ai/skills/%s.json" % cid, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " ", false))
	f.close()
