extends SceneTree
## 地图物件自检：godot --headless --path game -s res://tests/mapobj_check.gd
## 每张有玩法物件的决斗场地图：地刺、毒池、风扇、可破坏物件（草丛 / 箱子 / 垃圾桶 / 竹子）、图腾、妖精生成器与拾取。

var fails := 0
var fx_log: Array = []


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	var root_dir := ProjectSettings.globalize_path("res://assets_gen/pvf")
	_spikes(root_dir)
	_poison(root_dir)
	_fans(root_dir)
	_breakables(root_dir)
	_fairy(root_dir)
	print("MAPOBJ CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _world(root_dir: String, file: String) -> DnfWorld:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	w.set_map(DnfMap.load_map(root_dir, file))
	w.map_fx.connect(func(k, o, e): fx_log.append(k))
	return w


func _objs(w: DnfWorld, frag: String) -> Array:
	return w.map_objs.filter(func(m): return m.rel.contains(frag))


func _run(w: DnfWorld, ms: float) -> void:
	var t := 0.0
	while t < ms:
		w.step(DnfConst.TICK_MS)
		t += DnfConst.TICK_MS


func _spikes(root_dir: String) -> void:
	print("== 荆棘林 地刺")
	var w := _world(root_dir, "map/sepa/pvpmap_skycastle.map")
	var sp := _objs(w, "floorniddle")
	check(sp.size() == 87, "87 根地刺（%d）" % sp.size())
	var s: DnfMapObject = sp[0]
	var c := w.add_character("swordman_weaponmaster", 0, Vector3(s.pos.x, s.pos.y, 0), 1)
	var hp0 := c.hp
	_run(w, 200)
	check(c.hp < hp0, "站上地刺受到伤害（%d）" % int(hp0 - c.hp))
	check(not w.combo.has(c.get_instance_id()), "陷阱伤害不计入连击")
	w.free()


func _poison(root_dir: String) -> void:
	print("== 毒沼泽 毒池 / 泥潭池")
	var w := _world(root_dir, "map/sunderland/pvpmap_swamp2.map")
	var ps := _objs(w, "poisonswamp")
	check(ps.size() == 19, "19 个毒池（%d）" % ps.size())
	var p: DnfMapObject = ps[0]
	var c := w.add_character("fighter_striker", 0, Vector3(p.pos.x, p.pos.y, 0), 1)
	var hp0 := c.hp
	_run(w, 2500)
	check(c.status.has("poison"), "站进毒池中毒")
	check(c.hp < hp0, "中毒掉血（%d）" % int(hp0 - c.hp))
	w.free()
	var w2 := _world(root_dir, "map/sunderland/pvpmap_swamp.map")
	check(_objs(w2, "swamplarge").is_empty(), "泥潭池的泥潭没有异常状态（原版 int data 第 8 个 = -1），保持静态装饰")
	check(_objs(w2, "grasssunderland").size() == 47, "泥潭池 47 丛草可破坏（%d）" % _objs(w2, "grasssunderland").size())
	w2.free()


func _fans(root_dir: String) -> void:
	print("== 天空之城 风扇 / 财宝箱")
	var w := _world(root_dir, "map/sepa/pvpmap_skycastle2.map")
	var fans := _objs(w, "motorfan")
	check(fans.size() == 2, "两台风扇（%d）" % fans.size())
	var f: DnfMapObject = fans[0]
	var x0 := f.pos.x + f.fan_dir() * 200.0
	var c := w.add_character("gunner_ranger", 0, Vector3(x0, f.pos.y, 0), 1)
	c.pos.x = x0
	_run(w, 500)
	check(f.fan_blowing() and (c.pos.x - x0) * f.fan_dir() > 20.0, "风扇把人吹开（%.0f px）" % ((c.pos.x - x0) * f.fan_dir()))
	f.take_damage(int(f.hp_max) + 1)
	check(f.broken and not f.fan_blowing() and f.blocks(), "打碎宝石后风停，柱子仍挡路")
	var boxes := _objs(w, "squarebox")
	check(boxes.size() == 2 and boxes[0].hittable, "财宝箱可破坏")
	w.free()


func _breakables(root_dir: String) -> void:
	print("== 热血八番街 垃圾桶 / 追击歼灭战 竹子 / 雪山 图腾")
	var w := _world(root_dir, "map/odesa2/odesa_pvp.map")
	var tc: DnfMapObject = _objs(w, "trashcan")[0]
	check(tc.hp_max == 32000.0 and tc.blocks(), "垃圾桶 HP 32000、挡路")
	fx_log.clear()
	tc.take_damage(17000)
	check(fx_log.has("particle"), "HP ≤ 50% 时掉碎片（.act 触发器）")
	tc.take_damage(17000)
	check(tc.broken and not tc.blocks() and not tc.dead, "打碎后留下残骸、不再挡路")
	# 角色普攻打碎草丛
	var w2 := _world(root_dir, "map/sunderland/pvpmap_swamp.map")
	var g: DnfMapObject = _objs(w2, "grasssunderland")[0]
	var c := w2.add_character("swordman_weaponmaster", 0, Vector3(g.pos.x - 40, g.pos.y, 0), 1)
	c.inp.tap(DnfInput.Key.ATTACK)
	_run(w2, 800)
	check(g.broken or g.dead, "剑魂普攻打碎草丛")
	w2.free()
	var w3 := _world(root_dir, "map/counterattack/counterattack_pvp.map")
	var b: DnfMapObject = _objs(w3, "bamboo_cut1")[0]
	check(b.hp_max == 25000.0, "竹子 HP 25000")
	b.take_damage(30000)
	_run(w3, 100)
	check(b.dead, "竹子打碎后消失")
	check(not _objs(w3, "fruit_dumi").is_empty() and _objs(w3, "fruit_dumi")[0].blocks(), "果子是不可破坏的障碍（有画面）")
	var cut4: Array = _objs(w3, "bamboo_cut4")
	check(not cut4.is_empty() and not cut4[0].hittable and cut4[0].blocks(), "bamboo_cut4 没有 [hp max]：不可破坏的障碍")
	w3.free()
	var w4 := _world(root_dir, "map/bwanga/bwanga_pvp.map")
	var tt: Array = _objs(w4, "pvp_totem")
	check(tt.size() == 2 and tt[0].ani.is_valid(), "雪山 2 个图腾有画面（原版 .act）")
	var t0: DnfMapObject = tt[0]
	var c4 := w4.add_character("mage_elementalist", 0, Vector3(t0.pos.x, t0.pos.y - 40, 0), 1)
	_run(w4, 50)
	c4.pos = Vector3(t0.pos.x, t0.pos.y - 40, 0)
	w4.step(DnfConst.TICK_MS)
	check(t0.alpha < 1.0, "角色走到图腾后面图腾半透明")
	w.free()
	w4.free()


func _fairy(root_dir: String) -> void:
	print("== 死亡之塔 迅速妖精")
	var w := _world(root_dir, "map/deadtower/tower_pvp.map")
	var fac: DnfMapObject = _objs(w, "hastefairyfactory")[0]
	_run(w, 15100)
	var fs := _objs(w, "hastefairy").filter(func(m): return m.kind == "fairy")
	check(fs.size() == 1, "15 秒后刷出迅速妖精")
	if fs.is_empty():
		w.free()
		return
	var f: DnfMapObject = fs[0]
	var c := w.add_character("fighter_striker", 0, Vector3(f.pos.x, f.pos.y, 0), 1)
	fx_log.clear()
	_run(w, 300)
	check(f.broken, "碰到妖精即拾取")
	check(float(c.mods.get("move_rate", 1.0)) > 1.0, "获得迅速 buff（移速 ×%.2f）" % float(c.mods.get("move_rate", 1.0)))
	check(fx_log.has("fairy"), "发出拾取特效事件")
	c.pos = Vector3(f.pos.x + 300, f.pos.y, 0)   # 离开刷新点，别一出来就被拿走
	_run(w, 15200)
	check(_objs(w, "hastefairy").filter(func(m): return m.kind == "fairy" and not m.broken).size() == 1, "拿走后再过 15 秒刷新")
	w.free()
