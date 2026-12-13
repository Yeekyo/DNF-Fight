extends Node
## 渲染层自检（开发用，headless）：godot --headless --path game res://tests/render_check.tscn
## 4 个职业各放一遍全部主动技能，WorldView 跟随创建/销毁视图，检查纸娃娃图层、als 图层和无报错。

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for cid in Data.class_order:
		var w := DnfWorld.new()
		add_child(w)
		var me: DnfCharacter = w.add_character(cid, 0, Vector3(500, 90, 0), 1)
		w.add_character("swordman_weaponmaster", 1, Vector3(640, 90, 0), -1)
		var v := WorldView.new(w)
		v.show_boxes = true
		add_child(v)
		for i in 3:
			await get_tree().process_frame
		var mv: AniView = v.views.get(me.get_instance_id())
		check(mv != null and mv.appearance.size() >= 6, "%s 纸娃娃图层" % cid)
		var max_objs := 0
		for s in Data.classes[cid]["actives"]:
			me.pos = Vector3(500, 90, 0)
			me.cast(s["key"], true)
			for i in 40:
				await get_tree().physics_frame
				max_objs = max(max_objs, w.objects.size())
		check(v.views.size() == w.chars.size() + w.objects.size(), "%s 视图数与逻辑对象一致" % cid)
		print("%s 图层 %d  最多同时投射物 %d" % [cid, mv.appearance.size() if mv else 0, max_objs])
		v.queue_free()
		w.queue_free()
		await get_tree().process_frame
	# 动作查看器：每个职业的每个 ani 都加载并逐帧刷新一遍
	Game.root = self
	Game.goto("viewer")
	await get_tree().process_frame
	var vw = Game.current
	var total := 0
	for ci in Data.class_order.size():
		vw.cls_idx = ci
		vw._load_class()
		check(vw.anis.size() > 50, "%s 查看器动作列表" % Data.class_order[ci])
		for i in vw.anis.size():
			vw.sel = i
			vw._load_ani()
			var a: DnfAni = vw.view.ani
			for fi in a.frame_count():
				a.set_frame(fi)
				vw.view.refresh()
			total += 1
		await get_tree().process_frame
	print("查看器加载 ani %d 个" % total)
	Game.current.queue_free()
	print("RENDER CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(1 if fails else 0)
