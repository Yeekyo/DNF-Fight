extends "res://scripts/ui/screen_base.gd"
## 主菜单（DESIGN.md §6.2）：大厅背景 + “主菜单”窗口，菜单项为两列 channelslot 头像槽，下方说明框。
## 方向键按网格移动：↑↓ 换行（跨两项）、←→ 换列。

const WIN := Rect2(336, 62, 440, 400)   # 11 项两列 6 行（最后一行只有“退出”）
const COLS := 2
## channelslot 头像帧（每项一个，固定映射，见 DESIGN.md §6.2；动作查看器已从菜单移除，界面保留给导出自检用）
const AVATARS := [1, 4, 3, 5, 6, 7, 18, 9, 17, 13, 15]


func _ready() -> void:
	super._ready()
	title = "主菜单"
	items = [
		{"text": "闯关模式", "hint": "从 10 级一路打到斗神：原版决斗场段位，52 级开局，10 段解锁 60 级", "act": func(): _start("ladder")},
		{"text": "死亡之塔", "hint": "从第 1 层一路往上打：原版死亡之塔 APC 楼层，HP 跨层继承，段位解锁起始楼层", "act": func(): _start("tower")},
		{"text": "人机对战", "hint": "与 AI 对战：入门 / 熟练（练习场 APC）/ 高手", "act": func(): _start("pve")},
		{"text": "本地双人", "hint": "两人同机：键盘左右分区或两个手柄", "act": func(): _start("pvp")},
		{"text": "联机对战", "hint": "同一局域网的两台电脑对战：雷电线 / 网线直连最顺畅，Wi-Fi 请连 5GHz", "act": func(): Game.goto("netplay")},
		{"text": "练习场", "hint": "对木桩或 AI 练招：判定框、单帧步进、重置冷却", "act": func(): _start("training")},
		{"text": "战绩", "hint": "各职业段位、称号与人机 / 双人 / 闯关胜负", "act": func(): Game.goto("records")},
		{"text": "出招表", "hint": "4 个职业的技能、指令、冷却和 MP（公平决斗场）", "act": func(): Game.goto("movelist", {"back": "menu"})},
		{"text": "快捷栏", "hint": "调整每个职业快捷栏 12 格放哪些技能", "act": func(): Game.goto("quickslot", {"back": "menu"})},
		{"text": "设置", "hint": "音量、窗口、对局规则、键位", "act": func(): Game.goto("settings")},
		{"text": "退出", "hint": "退出游戏", "act": func(): get_tree().quit()},
	]
	hints = [[["↑", "↓", "←", "→"], "选择"], [["X"], "确认"], [["C"], "返回"]]
	Sfx.music("intro")


func _process(d: float) -> void:
	if pressing >= 0:
		super._process(d)
		return
	t += 1
	time += d
	var n := items.size()
	var s := sel
	if Inputs.menu("up"):
		s = sel - COLS
		if s < 0:   # 回绕到同一列最后一项
			s = sel % COLS
			while s + COLS < n:
				s += COLS
	elif Inputs.menu("down"):
		s = sel + COLS
		if s >= n:
			s = sel % COLS
	elif Inputs.menu("left") or Inputs.menu("right"):
		var col := sel % COLS
		s = sel + (1 if col == 0 else -1)
		if s >= n:
			s = sel
	if s != sel:
		sel = s
		Sfx.play("ui_move")
	if Inputs.menu("ok"):
		activate(sel)
		return
	if Inputs.menu("back"):
		Sfx.play("ui_back")
		# 全屏时主菜单的 Esc 先退出全屏（屏幕上没有别的退出入口）；只认键盘 Esc，C / Backspace / 手柄 B 仍是返回
		if not Settings.esc_exits_fullscreen():
			on_back()
		return
	_update_hints()
	queue_redraw()


func _update_hints() -> void:
	hints = [[["↑", "↓", "←", "→"], "选择"], [["X"], "确认"], [["C"], "返回"]]
	if Settings.is_fullscreen():
		hints.append([["Esc"], "退出全屏"])


func _start(mode: String) -> void:
	Game.match_cfg["mode"] = mode
	Game.goto("select")


func on_back() -> void:
	Game.goto("title")


func draw_screen() -> void:
	UiKit.lobby_bg(self)
	var c := UiKit.window(self, WIN, title)
	for i in items.size():
		var pos := Vector2(c.position.x + 10 + (i % COLS) * 208, c.position.y + 6 + (i / COLS) * 56)
		if i == pressing:
			pos += Vector2(0, 1)
		UiKit.menu_slot(self, pos, items[i]["text"], AVATARS[i % AVATARS.size()], i == sel, time)
	var b := Rect2(WIN.position.x, WIN.end.y + 14, WIN.size.x, 44)
	UiKit.info_box(self, b)
	UiKit.text(self, b.position + Vector2(16, 16), items[sel].get("hint", ""), "body", 12)
