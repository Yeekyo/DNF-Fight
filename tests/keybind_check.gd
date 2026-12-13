extends Node
## 键位设置自检：godot --headless --fixed-fps 60 --path game res://tests/keybind_check.tscn
## 虚拟键盘布局（键帽不重叠、三套默认方案的键都画得出来）+ 鼠标（点键选中动作、点行改键、改键时点虚拟键写入）。
## 只改内存里的 Settings.binds，结束时还原，不写设置文件。

var fails := 0


func _ready() -> void:
	Game.root = self
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _mb(p: Vector2) -> Array:
	var out := []
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		out.append(e)
	return out


func click(k, p: Vector2) -> void:
	for e in _mb(p):
		k._input(e)
	for i in 3:
		await get_tree().process_frame


func _run() -> void:
	var backup: Dictionary = Settings.binds.duplicate(true)
	var KB := load("res://scripts/ui/keybind.gd")
	var keys: Array = KB.layout()
	# 布局：键帽两两不重叠，全部在键盘范围内
	var overlap := 0
	for i in keys.size():
		var a: Rect2 = keys[i]["rect"]
		if a.end.x > KB.KB_W + 0.5 or a.end.y > KB.KB_H + 0.5:
			check(false, "键超出键盘范围：%d" % keys[i]["code"])
		for j in range(i + 1, keys.size()):
			if a.intersects(keys[j]["rect"]):
				overlap += 1
	check(overlap == 0, "键帽不重叠（重叠 %d 对）" % overlap)
	var codes := {}
	for k in keys:
		codes[int(k["code"])] = true
	var defs: Dictionary = Settings.defaults()
	for p in defs:
		for a in defs[p]:
			for c in defs[p][a]:
				check(codes.has(int(c)), "%s 方案 %s 的键 %s 在虚拟键盘上" % [p, a, OS.get_keycode_string(int(c))])
	Game.goto("keybind")
	for i in 3:
		await get_tree().process_frame
	var k = Game.current
	var c: Rect2 = k._content()
	var o: Vector2 = k._kb_origin(c)
	var rect_of := func(code: int) -> Rect2:
		for e in keys:
			if int(e["code"]) == code:
				return Rect2(e["rect"].position + o, e["rect"].size)
		return Rect2()
	# 点虚拟键 X → 选中“攻击”
	await click(k, rect_of.call(KEY_X).get_center())
	check(Settings.ACTIONS[k.sel] == "atk", "点 X 键选中攻击（实际 %s）" % Settings.ACTIONS[k.sel])
	# 点“快捷栏 1”行 → 选中；再点 → 等待按键；点虚拟键 K → 写入
	var s1: int = Settings.ACTIONS.find("s1")
	await click(k, k._row_rect(c, s1).get_center())
	check(k.sel == s1, "点行选中快捷栏 1")
	await click(k, k._row_rect(c, s1).get_center())
	for i in 8:
		await get_tree().process_frame
	check(k.waiting, "再点一次进入改键")
	await click(k, rect_of.call(KEY_K).get_center())
	check(not k.waiting and int(Settings.binds["solo"]["s1"][0]) == KEY_K, "改键中点虚拟键 K 写入快捷栏 1")
	# 点分页签切到双人 P2
	await click(k, k._tab_rect(c, 2).get_center())
	check(k.prof_idx == 2, "点分页签切换方案")
	Settings.binds = backup
	print("KEYBIND CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)
