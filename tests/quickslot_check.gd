extends Node
## 快捷栏设置自检：godot --headless --fixed-fps 60 --path game res://tests/quickslot_check.tscn
## 会临时改动 user://quickslots/swordman_weaponmaster.json，结束时恢复原样。
## 模拟按键：换格子 → X 挑技能 → 放入 / 互换 → Z 清空 → 恢复默认；鼠标拖拽（列表→格子、格子互换、拖出清空、点击选格）；
## 技能列表行（↑ 进入、↓ 浏览、X 放入目标格）、PageDown / 滚轮滚动、“已保存”提示、主菜单进入默认最近职业；
## 选人界面 Z 进入并返回；对战读取用户配置。

var fails := 0
const CID := "swordman_weaponmaster"


func _ready() -> void:
	Game.root = self
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = true
	Input.parse_input_event(e)
	for i in 3:
		await get_tree().process_frame
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	for i in 3:
		await get_tree().process_frame


## 直接把鼠标事件交给界面（绕过窗口缩放换算）：a 按下 → 经中点移动到 b → 松开。
func drag(q, a: Vector2, b: Vector2) -> void:
	q._input(_mb(a, true))
	for p in [a.lerp(b, 0.5), b]:
		var m := InputEventMouseMotion.new()
		m.position = p
		q._input(m)
		await get_tree().process_frame
	q._input(_mb(b, false))
	await get_tree().process_frame


func _mb(p: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	return e


func _run() -> void:
	# 测试和游戏共用 user:// 目录：先备份玩家自己的配置，结束时恢复
	var path := "user://quickslots/%s.json" % CID
	var backup = Data.quickslots(CID) if FileAccess.file_exists(path) else null
	Data.reset_quickslots(CID)
	var defaults := Data.default_quickslots(CID)
	Game.goto("quickslot", {"char": CID, "back": "menu"})
	await get_tree().process_frame
	var q = Game.current
	check(q.slots == defaults, "初始为默认配置")
	# 第 1 格 → X → ↓ 选下一个技能 → X 放入
	await key(KEY_X)
	check(q.picking, "X 进入挑技能")
	var before: String = q.slots[0]
	await key(KEY_DOWN)
	var want := String(q.view.skills()[q.view.sel].get("key", ""))
	await key(KEY_X)
	check(not q.picking and q.slots[0] == want, "放入技能 %s（原 %s）" % [want, before])
	var other: int = defaults.find(want)
	if other > 0:
		check(q.slots[other] == before, "已在第 %d 格的技能与原技能互换" % (other + 1))
	check(Data.quickslots(CID)[0] == want, "已保存到用户配置")
	check(q.saved_elapsed() >= 0.0 and q.saved_elapsed() < q.SAVED_SHOW, "保存后显示“已保存”提示")
	# → 第 2 格，Z 清空
	await key(KEY_RIGHT)
	await key(KEY_Z)
	check(q.slots[1] == "", "Z 清空第 2 格")
	# ↓ 到按钮行，恢复默认
	await key(KEY_DOWN)
	await key(KEY_X)
	check(q.slots == defaults and Data.quickslots(CID) == defaults, "恢复默认")
	# 技能列表行：按钮行 ↑ 快捷栏行 ↑ 技能列表行；↓ 浏览下一个技能；X 放入当前目标格（第 2 格）
	await key(KEY_UP)
	await key(KEY_UP)
	check(q.row == q.ROW_LIST, "↑ 进入技能列表行")
	var sel0: int = q.view.sel
	await key(KEY_DOWN)
	check(q.view.sel == sel0 + 1 and q.row == q.ROW_LIST, "技能列表行 ↓ 浏览下一个技能")
	var lk := String(q.view.skills()[q.view.sel].get("key", ""))
	await key(KEY_X)
	check(q.slots[q.slot_i] == lk and Data.quickslots(CID)[q.slot_i] == lk, "技能列表行 X 放入目标格 %d：%s" % [q.slot_i + 1, lk])
	await key(KEY_C)
	check(q.row == q.ROW_SLOTS, "技能列表行 C 回到快捷栏行")
	# PageDown / 滚轮：不在挑选模式也能滚动列表
	var n: int = q.view.skills().size()
	q.view.scroll = 0
	await key(KEY_PAGEDOWN)
	check(q.view.scroll == mini(MovelistView.ROWS, maxi(0, n - MovelistView.ROWS)), "PageDown 滚动一页（%d 个技能）" % n)
	var sc: int = q.view.scroll
	var w := InputEventMouseButton.new()
	w.button_index = MOUSE_BUTTON_WHEEL_UP
	w.pressed = true
	w.position = Vector2(650, 300)   # 不在列表上方也能滚
	q._input(w)
	check(q.view.scroll == maxi(0, sc - 1), "滚轮在任意位置滚动列表")
	Data.reset_quickslots(CID)
	q._load_class()
	# 鼠标：列表第 2 行拖到第 3 格 → 第 3 格拖到第 4 格互换 → 第 4 格拖出窗口清空 → 点击第 6 格
	var at: Vector2 = q._view_at()
	var bar: Rect2 = q._bar_content()
	var k1 := String(q.view.skills()[q.view.scroll + 1].get("key", ""))
	await drag(q, MovelistView.row_rect(at, 1).get_center(), q._slot_rect(2, bar).get_center())
	check(q.slots[2] == k1, "鼠标：列表拖到第 3 格放入 %s" % k1)
	var s3: String = q.slots[3]
	await drag(q, q._slot_rect(2, bar).get_center(), q._slot_rect(3, bar).get_center())
	check(q.slots[3] == k1 and q.slots[2] == s3, "鼠标：第 3、4 格互换")
	await drag(q, q._slot_rect(3, bar).get_center(), Vector2(400, 200))
	check(q.slots[3] == "", "鼠标：拖出快捷栏窗口清空")
	check(Data.quickslots(CID)[3] == "", "鼠标改动已保存")
	# 列表窗底部“撤销”按钮（原来是空的黑框凹槽）：点击撤销
	var ub := MovelistView.back_rect(q._view_at()).get_center()
	q._input(_mb(ub, true))
	q._input(_mb(ub, false))
	check(q.slots[3] == k1 and Data.quickslots(CID)[3] == k1, "点“撤销”按钮撤销清空并保存")
	# 刚拖出边框一点（窗口外 20px，小于 CLEAR_MARGIN）松手：不清空
	var near := Vector2(q._slot_rect(3, bar).get_center().x, q.BAR.position.y - 20.0)
	await drag(q, q._slot_rect(3, bar).get_center(), near)
	check(q.slots[3] == k1, "拖出边框不足 %d px 不清空（之前一出边框就清空）" % int(q.CLEAR_MARGIN))
	q._input(_mb(q._slot_rect(5, bar).get_center(), true))
	q._input(_mb(q._slot_rect(5, bar).get_center(), false))
	check(q.row == q.ROW_SLOTS and q.slot_i == 5, "鼠标：点击选中第 6 格")
	Data.reset_quickslots(CID)
	# 主菜单进入：默认打开最近一次对战用过的职业
	var last_p1 = Game.match_cfg.get("p1")
	Game.match_cfg["p1"] = "swordman_berserker"
	Game.goto("quickslot", {"back": "menu"})
	await get_tree().process_frame
	check(Game.current.view.cid == "swordman_berserker", "主菜单进入默认最近职业")
	Game.match_cfg["p1"] = last_p1
	# 选人界面 Z → 快捷栏 → C 返回选人
	Game.match_cfg["mode"] = "pve"
	Game.goto("select")
	for i in 5:
		await get_tree().process_frame
	await key(KEY_Z)
	check(Game.current.get_script().resource_path.ends_with("quickslot.gd"), "选人界面 Z 进入快捷栏设置")
	await key(KEY_C)
	check(Game.current.get_script().resource_path.ends_with("select.gd"), "C 返回选人界面")
	# 对战读取用户配置
	var custom := defaults.duplicate()
	custom[0] = ""
	Data.save_quickslots(CID, custom)
	Game.match_cfg = {"mode": "pve", "p1": CID, "p2": "fighter_striker", "difficulty": "skilled", "stage": 2, "p1_level": 60, "p2_level": 60}
	Game.goto("battle")
	await get_tree().physics_frame
	check(Game.current.slots[0] == custom, "对战使用用户快捷栏")
	Data.reset_quickslots(CID)
	if backup != null:
		Data.save_quickslots(CID, backup)
	print("QUICKSLOT CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)
