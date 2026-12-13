extends "res://scripts/ui/screen_base.gd"
## 选择职业（DESIGN.md §6.3）。P1 先选；双人模式 P2 再选，否则 P1 选对手，人机 / 练习场最后选 AI 难度。
## ↑↓ 切换职业，←→ 调整等级（42 / 52 / 60，见 data/config/levels.json：低等级没有觉醒、属性打折）或 AI 难度。
## 闯关模式（mode = "ladder"）：只选自己的职业，等级只能选该职业已解锁的（Records.unlocked_levels），确认后进段位界面。
## 鬼剑士四个转职可选武器（需求 R-5；2026-12-13 起鬼泣 / 狂战士 / 阿修罗也可选）：Q / E（手柄 LB / RB）切换 短剑 / 太刀 / 巨剑 / 钝器 / 光剑，信息框多一行“武器”；存 match_cfg p1_weapon / p2_weapon。
## 原版素材：国服“角色转职”界面（interface2/classchange/*）—— 背景、职业按钮四态、职业资料卡、转职立绘；
## 选角色星光（interface/selectcharactereffectanimation，加色混合）。

## 两级：顶部基础职业分页签（Data.JOBS，5 个基础职业），左列为当前基础职业的 4 个转职（未实现 = 禁用态按钮）。
## ↑↓ 按“基础职业 → 转职”顺序遍历全部已实现职业（Data.class_order），跨基础职业时分页签自动切换。
const TAB_POS := Vector2(14, 48)
const TAB_W := 76.0           # 5 个基础职业签（暗夜使者 2026-12-13 移除后恢复 76 宽）
const BT_POS := Vector2(14, 90)
const BT_DY := 62.0
## 立绘：高 500，顶边 y=100，水平中心按职业微调（立绘构图不同；剑魂、散打的人物偏右，枪手画幅最宽）
const PORTRAIT_H := 500.0
const PORTRAIT_CX := {"swordman_weaponmaster": 370.0, "fighter_striker": 370.0, "gunner_ranger": 450.0, "mage_elementalist": 360.0,
	"swordman_soulbender": 400.0, "swordman_berserker": 380.0, "fighter_nenmaster": 360.0, "fighter_grappler": 450.0,
	"gunner_launcher": 450.0, "priest_exorcist": 420.0, "mage_witch": 380.0, "priest_crusader": 400.0, "priest_infighter": 420.0,
	"priest_avenger": 400.0}
const FADE_W := 80.0           # 立绘左缘硬切边 → 左侧 80px 透明度渐变（代码绘制）
const STAR_POS := Vector2(290, 130)
const STAR_MS := 90.0          # 估：星光下落每帧时长
const INFO := Rect2(500, 400, 284, 150)

var cur := [0, 1]
var lv := [60, 60]
var step := 0          # 0: P1 职业，1: P2/对手职业，2: 难度（双人模式没有）
var diff_idx := 1
var mode := "pve"
var _press := 0.0      # 确认按钮“按下”帧剩余秒数
var _stars: Node2D
var _z_prev := true    # 进入界面时按住的 Z 不算
var weapon := ["katana", "katana"]
var _qe_prev := true   # 进入界面时按住的 Q / E 不算


func _ready() -> void:
	super._ready()
	mode = Game.match_cfg["mode"]
	var order: Array = Data.class_order
	cur[0] = max(0, order.find(Game.match_cfg.get("p1", order[0])))
	cur[1] = max(0, order.find(Game.match_cfg.get("p2", order[min(1, order.size() - 1)])))
	diff_idx = max(0, Data.difficulty["order"].find(Game.match_cfg.get("difficulty", "skilled")))
	lv = [int(Game.match_cfg.get("p1_level", 60)), int(Game.match_cfg.get("p2_level", 60))]
	for i in 2:
		var w := String(Game.match_cfg.get("p%d_weapon" % (i + 1), ""))
		weapon[i] = w if w != "" else "katana"
	if mode in ["ladder", "tower"]:
		_clamp_ladder_level()
	_stars = Node2D.new()
	_stars.material = UiKit.add_material()
	_stars.draw.connect(_draw_stars)
	add_child(_stars)
	Sfx.music("characterselectstage")


func _process(d: float) -> void:
	t += 1
	time += d
	_stars.queue_redraw()
	if _press > 0.0:
		_press -= d
		if _press <= 0.0:
			_advance()
		queue_redraw()
		return
	# Z：编辑当前职业的快捷栏（人类玩家的职业，选 CPU 对手时不提供），返回后保留已选内容
	var z := Input.is_physical_key_pressed(KEY_Z)
	if z and not _z_prev and step < 2 and (step == 0 or mode == "pvp"):
		_z_prev = z
		_store_cfg()
		Sfx.play("ui_ok")
		Game.goto("quickslot", {"char": Data.class_order[cur[_who()]], "back": "select"})
		return
	_z_prev = z
	_weapon_input()
	var n := Data.class_order.size()
	var who := 0 if step == 0 else 1
	if step < 2:
		if Inputs.menu("up"):
			cur[who] = (cur[who] - 1 + n) % n; Sfx.play("ui_move")
			_clamp_ladder_level()
		if Inputs.menu("down"):
			cur[who] = (cur[who] + 1) % n; Sfx.play("ui_move")
			_clamp_ladder_level()
		var lvs: Array = _levels_for(who)
		var li := maxi(0, lvs.find(lv[who]))
		if Inputs.menu("right"):
			lv[who] = int(lvs[mini(li + 1, lvs.size() - 1)]); Sfx.play("ui_move")
		if Inputs.menu("left"):
			lv[who] = int(lvs[maxi(li - 1, 0)]); Sfx.play("ui_move")
	else:
		var dn: int = Data.difficulty["order"].size()
		if Inputs.menu("left") or Inputs.menu("up"):
			diff_idx = (diff_idx - 1 + dn) % dn; Sfx.play("ui_move")
		if Inputs.menu("right") or Inputs.menu("down"):
			diff_idx = (diff_idx + 1) % dn; Sfx.play("ui_move")
	if Inputs.menu("ok"):
		Sfx.play("ui_ok")
		_press = PRESS_MS / 1000.0
		queue_redraw()
		return
	if Inputs.menu("back"):
		Sfx.play("ui_back")
		if step == 0:
			Game.goto("menu")
			return
		step -= 1
	queue_redraw()


## 确认（按下帧显示完后）：进入下一步或开始。
func _advance() -> void:
	if mode in ["ladder", "tower"]:   # 闯关 / 死亡之塔：选完自己的职业就进段位界面 / 死亡之塔界面
		_store_cfg()
		Game.goto(mode)
		return
	step += 1
	if step == 2 and mode == "pvp":
		step = 3
	if step < 3:
		return
	_store_cfg()
	if mode == "training":
		Game.match_cfg["stage"] = 0
		Game.goto("battle")
	else:
		Game.goto("stage")


## Q / E（手柄 LB / RB）：当前选择方是剑魂时切换武器类型。
func _weapon_input() -> void:
	var dir := 0
	var q := Input.is_physical_key_pressed(KEY_Q)
	var e := Input.is_physical_key_pressed(KEY_E)
	for dev in Input.get_connected_joypads():
		q = q or Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER)
		e = e or Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER)
	var now := q or e
	if now and not _qe_prev and step < 2:
		dir = -1 if q else 1
	_qe_prev = now
	var types := _weapon_types(Data.class_order[cur[_who()]])
	if dir == 0 or types.is_empty():
		return
	var ids: Array = types.map(func(x): return x["id"])
	var w := _who()
	weapon[w] = ids[(maxi(0, ids.find(weapon[w])) + dir + ids.size()) % ids.size()]
	Sfx.play("ui_move")


## 职业可选武器 [{id, name}]（assets_gen/classes/<cid>.json 的 weapon_types；鬼剑士四个转职有）。
func _weapon_types(cid: String) -> Array:
	var c = Res.json("classes/%s.json" % cid)
	return c.get("weapon_types", []) if c is Dictionary else []


func _store_cfg() -> void:
	for i in 2:
		var has_w := not _weapon_types(Data.class_order[cur[i]]).is_empty()
		Game.match_cfg["p%d_weapon" % (i + 1)] = weapon[i] if has_w else ""
	Game.match_cfg["p1"] = Data.class_order[cur[0]]
	Game.match_cfg["p2"] = Data.class_order[cur[1]]
	Game.match_cfg["difficulty"] = Data.difficulty["order"][diff_idx]
	Game.match_cfg["p1_level"] = lv[0]
	Game.match_cfg["p2_level"] = lv[1]


## 可选等级：闯关只能选已解锁的（42 始终可选），其它模式全部。
func _levels_for(who: int) -> Array:
	if mode in ["ladder", "tower"] and who == 0:
		return Records.unlocked_levels(Data.class_order[cur[0]])
	return Data.levels.get("levels", [60])


func _clamp_ladder_level() -> void:
	if not mode in ["ladder", "tower"]:
		return
	var lvs := _levels_for(0)
	if not lv[0] in lvs:
		lv[0] = int(lvs[-1])


func _who() -> int:
	return 0 if step == 0 else 1


func _p2_label() -> String:
	return "P2" if mode == "pvp" else "CPU"


func draw_screen() -> void:
	UiKit.prep_bg(self)
	UiKit.title_text(self, Vector2(14, 8), "选择角色", 24)
	_draw_steps()
	var cid: String = Data.class_order[cur[_who()]]
	var c: Dictionary = Data.classes[cid]
	_draw_portrait(c)
	_draw_buttons()
	_draw_card(c)
	_draw_info(c)
	var lr := "调整难度" if step == 2 else "调整等级"
	hints = [[["↑", "↓"], "切换职业"], [["←", "→"], lr], [["X"], "确认"], [["C"], "返回"]] if step < 2 \
		else [[["←", "→"], lr], [["X"], "确认"], [["C"], "返回"]]
	if step < 2 and (step == 0 or mode == "pvp"):
		hints.insert(3, [["Z"], "快捷栏"])
	if step < 2 and not _weapon_types(cid).is_empty():
		hints.insert(2, [["Q", "E"], "武器"])


## 顶栏右侧步骤：P1 职业 › 对手职业 › AI 难度（当前步骤用强调色）。
func _draw_steps() -> void:
	var labels := ["P1 职业", "P2 职业" if mode == "pvp" else ("木桩职业" if mode == "training" else "对手职业")]
	if mode == "ladder":
		labels = ["闯关 · 选择职业"]
	elif mode == "tower":
		labels = ["死亡之塔 · 选择职业"]
	elif mode != "pvp":
		labels.append("AI 难度")
	var x := 790.0
	for i in range(labels.size() - 1, -1, -1):
		x -= UiKit.text_width(labels[i], 12)
		UiKit.text(self, Vector2(x, 14), labels[i], "accent" if i == mini(step, labels.size() - 1) else "hint", 12)
		if i > 0:
			x -= 18.0
			UiKit.text(self, Vector2(x + 5, 14), "›", "hint", 12)


## 转职立绘：高 PORTRAIT_H，左侧 FADE_W 像素逐列渐隐（原图左缘是硬切边）。
func _draw_portrait(c: Dictionary) -> void:
	var pt: Dictionary = c.get("portrait", {})
	var f := Res.frame(String(pt.get("img", UiArt.IMG_CLASS)), int(pt.get("idx", -1)))
	if f.is_empty():
		return
	var r: Rect2 = f["region"]
	var tex: Texture2D = f["tex"]
	var sc := PORTRAIT_H / r.size.y
	var w := r.size.x * sc
	var x0: float = PORTRAIT_CX.get(c["id"], 370.0) - w / 2.0
	var y0 := 100.0
	var strip := 2.0
	var x := 0.0
	while x < FADE_W:
		var a := (x + strip * 0.5) / FADE_W
		draw_texture_rect_region(tex, Rect2(x0 + x, y0, strip, PORTRAIT_H), Rect2(r.position.x + x / sc, r.position.y, strip / sc, r.size.y), Color(1, 1, 1, a))
		x += strip
	draw_texture_rect_region(tex, Rect2(x0 + FADE_W, y0, w - FADE_W, PORTRAIT_H),
		Rect2(r.position.x + FADE_W / sc, r.position.y, r.size.x - FADE_W / sc, r.size.y))


## 右上职业资料卡：原版 classchange_txt（帧号 = classchange_bt 序号，自带职业名 / 觉醒名 / 简介 / 推荐属性）。
## 没有资料卡帧的职业（classchange_txt 里是空帧，例如已移除的暗夜使者，见 backup/thief）改用代码绘制同样布局：
## 职业名（金色标题字）、觉醒名、半透明说明带（简介 + 推荐属性 / 防具，取 classes.json 的 card 字段）。
const CARD_POS := Vector2(380, 70)
const CARD_CX := 593.0         # 原版资料卡（407 宽，偏移 +10）的水平中心


func _draw_card(c: Dictionary) -> void:
	var bt := Data.bt_index_of(c["id"])
	if UiKit.size_of(UiKit.CC_TXT, bt).x > 1.0:
		UiKit.put(self, UiKit.CC_TXT, bt, CARD_POS, 1.0, Color.WHITE, true)
		return
	var card: Dictionary = c.get("card", {})
	var x0 := CARD_CX - 203.0
	UiKit.title_text(self, Vector2(x0, 92), String(c.get("name", "")), 24, HORIZONTAL_ALIGNMENT_CENTER, 407.0)
	UiKit.text(self, Vector2(x0, 132), "觉醒名：" + String(c.get("awaken_title", "")), "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, 407.0)
	# 说明带（代码绘制：原版资料卡中部的半透明横带，两端渐隐）
	var y0 := 161.0
	var y1 := 221.0
	var mid := Color(0, 0, 0, 0.6)
	var clear := Color(0, 0, 0, 0)
	draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(CARD_CX, y0), Vector2(CARD_CX, y1), Vector2(x0, y1)]),
		PackedColorArray([clear, mid, mid, clear]))
	draw_polygon(PackedVector2Array([Vector2(CARD_CX, y0), Vector2(x0 + 407.0, y0), Vector2(x0 + 407.0, y1), Vector2(CARD_CX, y1)]),
		PackedColorArray([mid, clear, clear, mid]))
	draw_line(Vector2(x0 + 50, y0), Vector2(x0 + 357, y0), Color(1, 1, 1, 0.35))
	draw_line(Vector2(x0 + 50, y1), Vector2(x0 + 357, y1), Color(1, 1, 1, 0.35))
	UiKit.text(self, Vector2(x0, y0 + 13), String(card.get("desc", "")), "body", 12, HORIZONTAL_ALIGNMENT_CENTER, 407.0)
	UiKit.text(self, Vector2(x0, y0 + 37), "推荐属性：%s  |  推荐防具：%s" % [card.get("stat", ""), card.get("armor", "")],
		"accent", 12, HORIZONTAL_ALIGNMENT_CENTER, 407.0)


## 星光下落循环（加色，子节点 _stars 上画）。
func _draw_stars() -> void:
	var k := int(time * 1000.0 / STAR_MS) % 12
	UiKit.put(_stars, UiKit.SEL_ANI, k, STAR_POS)


## 顶部基础职业分页签 + 左列当前基础职业的转职按钮：焦点 = 悬停态，已确认 = 选中态，未实现 = 禁用态；
## 右侧蓝 / 红小三角标出 P1 / P2(CPU)（只在该方职业属于当前基础职业时显示）。
func _draw_buttons() -> void:
	var who := _who()
	var focus_cid: String = Data.class_order[cur[who]]
	var ji := Data.job_index_of(focus_cid)
	for i in Data.JOBS.size():
		UiKit.tab(self, Rect2(TAB_POS + Vector2(i * (TAB_W + 2), 0), Vector2(TAB_W, 20)), Data.JOBS[i]["name"], "selected" if i == ji else "normal")
	var subs: Array = Data.JOBS[ji]["subs"]
	for row in subs.size():
		var cid: String = subs[row][1]
		var st := 3
		if cid != "":
			var i := Data.class_order.find(cid)
			st = 0
			if step < 2 and i == cur[who]:
				st = 1
			elif (step >= 1 and i == cur[0]) or (step >= 2 and i == cur[1]):
				st = 2
		var pos := BT_POS + Vector2(0, row * BT_DY)
		UiKit.put(self, UiKit.CC_BT, int(subs[row][0]) * 4 + st, pos, 1.0, Color.WHITE, true)
		if cid == "":
			UiKit.text(self, pos + Vector2(8, 38), "后续开放", "hint", 12)
	_badge_for(cur[0], ji, 0, "P1", UiKit.STYLE["blue"], "blue")
	if step >= 1:
		_badge_for(cur[1], ji, 1, _p2_label(), UiKit.STYLE["red"], "red")


func _badge_for(i: int, ji: int, slot: int, label: String, col: Color, style: String) -> void:
	var cid: String = Data.class_order[i]
	var subs: Array = Data.JOBS[ji]["subs"]
	for row in subs.size():
		if subs[row][1] == cid:
			_badge(row, slot, label, col, style)


## 角标（代码绘制）：按钮右缘的小三角 + 文字；slot 0 在上、1 在下（同一职业两方都选时不重叠）。
func _badge(i: int, slot: int, label: String, col: Color, style: String) -> void:
	var y := BT_POS.y + i * BT_DY + (4.0 if slot == 0 else 30.0)
	var x := BT_POS.x + 141.0
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x + 12, y), Vector2(x, y + 12)]), col)
	UiKit.text(self, Vector2(x + 2, y + 12), label, style, 12)


## 右下信息框：等级 / AI 难度数值行、公平决斗场属性、觉醒、确认按钮。
func _draw_info(c: Dictionary) -> void:
	var who := _who()
	var types := _weapon_types(c["id"]) if step < 2 else []
	var extra := 32.0 if not types.is_empty() else 0.0   # 剑魂多一行“武器”：信息框向上加高
	UiKit.info_box(self, Rect2(INFO.position - Vector2(0, extra), INFO.size + Vector2(0, extra)))
	var level: int = lv[who]
	UiKit.value_row(self, Rect2(514, 410 - extra, 256, 28), "等级", "Lv %d" % level, step < 2, time)
	if not types.is_empty():
		var wname := ""
		for t in types:
			if t["id"] == weapon[who]:
				wname = t["name"]
		UiKit.value_row(self, Rect2(514, 410, 256, 28), "武器  [Q][E]", wname, false, time)
	var y := 442.0
	if mode in ["ladder", "tower"]:   # 闯关 / 死亡之塔：显示该职业当前段位（原版小图标）与解锁情况，代替 AI 难度行
		var rc: Dictionary = Records.cls(c["id"])
		UiKit.text(self, Vector2(524, y + 6), "段位", "body", 12)
		UiKit.put(self, Records.RANK_SMALL, Records.rank_small(int(rc["rank"]), int(rc["title"])), Vector2(560, y + 5), 1.0, Color.WHITE, true)
		var locked: Array = Data.levels.get("levels", [60]).filter(func(x): return not int(x) in _levels_for(0))
		if not locked.is_empty():
			UiKit.text(self, Vector2(620, y + 6), "Lv%d 未解锁" % int(locked[0]), "hint", 12)
			# 写明解锁途径（ladder.json unlock_levels：按该职业闯关历史最高段位）
			var need := int(Records.cfg.get("unlock_levels", {}).get(str(int(locked[0])), 0))
			UiKit.text(self, Vector2(524, y + 24), "闯关历史最高达到 %s 解锁 Lv%d" % [Records.rank_name(need), int(locked[0])], "warn", 12)
			y += 18.0
		y += 32.0
	elif mode != "pvp":
		var order: Array = Data.difficulty["order"]
		UiKit.value_row(self, Rect2(514, y, 256, 28), "AI 难度", Data.difficulty[order[diff_idx]]["name"], step == 2, time)
		y += 32.0
	else:
		y += 4.0
	var scale := float(Data.level_opts(level)["stat_scale"])
	var st: Dictionary = c["stats"]
	var hp := int(float(st.get("HP MAX", 0)) * (scale if "HP MAX" in DnfCharacter.SCALED_STATS else 1.0))
	var pa := int(float(st.get("physical attack", 0)) * (scale if "physical attack" in DnfCharacter.SCALED_STATS else 1.0))
	var ma := int(float(st.get("magical attack", 0)) * (scale if "magical attack" in DnfCharacter.SCALED_STATS else 1.0))
	UiKit.text(self, Vector2(524, y), "HP %d   物攻 %d   魔攻 %d" % [hp, pa, ma], "hint", 12)
	var awk_lv := int(Data.skill(c["id"], c["awakening"]).get("required_level", 48))
	if level >= awk_lv:
		UiKit.text(self, Vector2(524, y + 16), "觉醒：" + String(c.get("awakening_name", "")).replace(" ", ""), "awaken", 12)
	else:
		UiKit.text(self, Vector2(524, y + 16), "%d 级学会觉醒（本等级无觉醒）" % awk_lv, "warn", 12)
	UiKit.button(self, Rect2(592, 518, 100, 23), "确认", "pressed" if _press > 0.0 else "normal")
