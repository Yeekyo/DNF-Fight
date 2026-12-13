extends Node2D
## 对战 HUD（原版素材，UiArt）：
##   顶部（按决斗场录像的布局）：两侧头像，蓝队 / 红队长条（HP 红→橙→黄渐变 + 延迟消失段，下方细 MP 条），中间 VS。
##         录像里那套带闪电的血条框是更新版本的界面，客户端包里没有，框体用代码画；VS 用公平决斗场的原版字。
##   右下：计时器 分′秒″百分秒（原版 pvptimecount 数字和底板）。
##   连击：原版 common/etc/combo 的“N连击数!”（数字颜色随连击数变）、“总计 X%”，连击结束后再显示“伤害-”总伤害。
##   底部：原版 HUD 条（interface2/hud/hud 第 0 帧）放在 y=488，HP / MP 球按比例从下往上填充，
##         快捷栏 1~6（右下一排）、7~12（上方扩展一排）画原版技能图标；冷却中变暗 + 秒数，MP 不足显示灰色图标
##         左侧原版物品格（决斗场不能用消耗品）改为 P1 的增益 / 异常状态（最多 6 个，按剩余时间）；
##         上方短框“Lv60”+ 长条：职业名与决斗经验进度（原版经验条帧）；中间圆盘 5 个原版菜单按钮（灰色禁用态，装饰）；
##         “SP”框显示本局 P1 的最高连击数
##   双人时 P2 的快捷栏 1~6 以小图标显示在右上
## 只读 battle 的状态。

const BAR_Y := 488.0
const SLOT_X := 485.0
const SLOT_DX := 35.0
const SLOT_Y := [76.0, 38.0]      # 第 1 排（1~6）、第 2 排（7~12），相对 HUD 条
const SLOT_SIZE := 31.0
const ITEM_X := 110.0             # 左侧 6 个物品格（相对 HUD 条，量自 hud 第 0 帧）：x0、间距同快捷栏，y = SLOT_Y[0]
const LV_BOX := Rect2(86, 56, 48, 14)      # 物品格上方短框
const EXP_BAR := Vector2(139, 61)          # 长条下半（145×9，原版绿色经验条帧 4 正好填满）
const EXP_TEXT := Rect2(135, 50, 150, 22)  # 职业名 + 决斗经验文字压在两条长条上
const DIAL := [Vector2(404, 58), Vector2(377, 70), Vector2(431, 70), Vector2(366, 96), Vector2(442, 96)]   # 圆盘 5 个小圆圆心
const DIAL_ICONS := [93, 94, 95, 96, 97]   # 原版菜单按钮灰色禁用态：角色 / 物品 / 技能 / 任务 / 系统（只有这一套是完整的 5 个）
const SP_BOX := Rect2(388, 92, 34, 13)     # “SP”字下面的蓝框
const IMG_STATUS := "interface/status_icon"
## 异常状态没有原版图标（status_icon 只有属性升降），用两字名 + 颜色
const STATUS_TEXT := {"stun": ["眩晕", "#ffe066"], "freeze": ["冰冻", "#8fdcff"], "hold": ["束缚", "#d0b0ff"],
	"slow": ["减速", "#9fb4ff"], "burn": ["灼烧", "#ff8a40"], "poison": ["中毒", "#8fe060"], "bleeding": ["出血", "#ff5050"],
	"lightning": ["感电", "#fff27a"], "blind": ["失明", "#c0c0c0"], "curse": ["诅咒", "#c070ff"], "stone": ["石化", "#bfae90"],
	"sleep": ["睡眠", "#a0c8ff"], "confuse": ["混乱", "#ff9ad8"]}
const ORB_HP := Vector2(12, 41)   # HP 球左上角（相对 HUD 条）
const ORB_MP := Vector2(732, 41)
const TOP_BW := 296.0             # 顶部长条宽度
const TOP_X := 54.0               # P1 长条左端（P2 对称）
const HP_RECT := Vector2(18, 14)  # HP 条 y、高
const MP_RECT := Vector2(34, 5)   # MP 条 y、高
## HP 渐变（从头像一侧到中间）：红 → 橙 → 黄（取自录像）
const HP_STOPS := [[0.0, Color("#c81414")], [0.55, Color("#f2641a")], [1.0, Color("#ffd42a")]]
const MP_STOPS := [[0.0, Color("#1d4fe0")], [1.0, Color("#4fc4ff")]]
const TEAM := [["蓝队", Color("#5fb4ff"), Color("#1b3f8a")], ["红队", Color("#ff6650"), Color("#8a1b1b")]]
## 连击数字颜色档位（估：录像里 5、10 连是蓝色，13 连是黄色）：[最少连击, “0”的帧, “连击数!”的帧]
const COMBO_TIERS := [[21, 22, 32], [11, 11, 21], [0, 0, 10]]
const COMBO_HOLD := 1.6           # 连击结束后提示保留的秒数（估）

var battle
var _awk_t := 0.0
var _awk_name := ""
var _awk_skill: Dictionary = {}
var _time := 0.0                 # 秒（暂停菜单高亮呼吸）
var _max_combo := [0, 0]          # 本场各方最高连击（底部“SP”框显示 P1 的）
var _exp := []                    # P1 职业决斗经验 [已得, 本档跨度]，开场取一次
var _icon_cache := {}             # buff key -> 技能数据（{} = 没找到）
var _cmb := [{}, {}]              # 攻击方 i 的连击显示：hits / dmg / pct / pop / end（结束后经过的秒数，-1 = 进行中）


func _process(delta: float) -> void:
	_awk_t = maxf(0.0, _awk_t - delta)
	_banner_t += delta
	_time += delta
	if battle != null and battle.players.size() == 2 and battle.world != null:
		for i in 2:
			_track_combo(i, delta)
	queue_redraw()


## 记录攻击方 i 对另一方的连击（world.combo 以被打者为键，受击恢复时清除）。
func _track_combo(i: int, delta: float) -> void:
	var tgt: DnfCharacter = battle.players[1 - i]
	var c: Dictionary = battle.world.combo.get(tgt.get_instance_id(), {})
	var st: Dictionary = _cmb[i]
	var hits := int(c.get("hits", 0))
	if hits > 0:
		if hits != int(st.get("hits", 0)) or float(st.get("end", -1.0)) >= 0.0:
			st["pop"] = 1.0
		st["hits"] = hits
		_max_combo[i] = maxi(_max_combo[i], hits)
		st["dmg"] = int(c.get("dmg", 0))
		st["pct"] = float(c.get("dmg", 0)) / maxf(1.0, tgt.hp_max) * 100.0
		st["end"] = -1.0
	elif st.has("hits"):
		st["end"] = 0.0 if float(st.get("end", -1.0)) < 0.0 else float(st["end"]) + delta
		if st["end"] > COMBO_HOLD:
			st.clear()
	if st.has("pop"):
		st["pop"] = maxf(0.0, float(st["pop"]) - delta * 7.0)


## 觉醒提示：画面变暗 + 技能图标和名字（客户端没有 60 版觉醒过场图）。
func show_awakening(skill_data: Dictionary) -> void:
	_awk_t = 1.2
	_awk_skill = skill_data
	_awk_name = String(skill_data.get("name", "")).replace(" ", "")


func _t(pos: Vector2, s: String, size: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	var f := Data.ui_font()
	draw_string_outline(f, pos, s, align, width, size, 4, Color(0, 0, 0, 0.85))
	draw_string(f, pos, s, align, width, size, col)


func _draw() -> void:
	if battle == null or battle.players.size() < 2:
		return
	_awakening()
	for i in 2:
		_top(i)
	_vs()
	_timer()
	_combo()
	_bottom()
	_center_text()
	if battle.mode == "training":
		_training()
	if battle.paused:
		_pause()


# ------------------------------------------------------------------ 顶部
func _top(i: int) -> void:
	var c: DnfCharacter = battle.players[i]
	var info: Dictionary = Data.classes.get(c.cid, {})
	var left := i == 0
	var bw := TOP_BW
	var x0 := TOP_X if left else 800.0 - TOP_X - bw
	var team: Array = TEAM[i]
	# 头像框
	var face := Rect2(6 if left else 800 - 6 - 44, 6, 44, 40)
	draw_rect(face.grow(2), Color(0, 0, 0, 0.85))
	UiArt.portrait_head(self, info, face, not left)
	draw_rect(face.grow(1), team[1], false, 2)
	# 长条框：深色底 + 队伍色描边，队名压在上沿正中
	var frame_r := Rect2(x0 - 3, 14, bw + 6, 29)
	draw_rect(frame_r, Color(0.02, 0.03, 0.08, 0.88))
	draw_rect(frame_r, team[2], false, 2)
	draw_line(frame_r.position + Vector2(0, 1), frame_r.position + Vector2(frame_r.size.x, 1), Color(team[1], 0.6), 1)
	_t(Vector2(x0, 13), team[0], 12, team[1], HORIZONTAL_ALIGNMENT_CENTER, bw)
	# HP：底色 → 延迟段 → 渐变填充；MP 细条
	var hp := clampf(c.hp / maxf(1.0, c.hp_max), 0.0, 1.0)
	var mp := clampf(c.mp / maxf(1.0, c.mp_max), 0.0, 1.0)
	var late: float = battle.hp_late[i]
	var hr := Rect2(x0, HP_RECT.x, bw, HP_RECT.y)
	draw_rect(hr, Color("#0a1430"))
	_fill(hr, late, left, [[0.0, Color(1, 0.95, 0.85, 0.85)], [1.0, Color(1, 0.95, 0.85, 0.85)]])
	_fill(hr, hp, left, HP_STOPS)
	draw_rect(Rect2(hr.position, Vector2(bw, 3)), Color(1, 1, 1, 0.18))
	var mr := Rect2(x0, MP_RECT.x, bw, MP_RECT.y)
	draw_rect(mr, Color("#0a1430"))
	_fill(mr, mp, left, MP_STOPS)
	# 名字压在 HP 条上（靠头像一侧）
	var name := "%s  Lv%d" % [c.display_name if c.display_name != "" else String(info.get("name", c.cid)), c.level]   # 死亡之塔 APC 显示原名
	if battle.mode == "pvp":
		name = battle.player_label(i) + "  " + name
	_t(Vector2(x0 + 5, 29) if left else Vector2(x0, 29), name, 12, Color.WHITE,
		HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, -1.0 if left else bw - 5)
	if battle.rounds_to_win > 1:
		for k in battle.rounds_to_win:
			var cx: float = (x0 + bw - 8 - k * 16) if left else (x0 + 8 + k * 16)
			draw_circle(Vector2(cx, 51), 5, Color("#ffd24a") if battle.wins[i] > k else Color(0, 0, 0, 0.6))
			draw_arc(Vector2(cx, 51), 5, 0, TAU, 16, Color(0, 0, 0, 0.9), 1)
	if not left and battle.mode == "pvp" and not battle.player_sources[1].is_empty():   # 本地双人：P2 快捷栏画在右上
		_mini_slots(1, Vector2(x0 + bw - 6 * 22.0, 58))


## 按比例画渐变条：stops 从头像一侧（P1 左、P2 右）排到中间；比例减少时从中间一侧往头像方向缩。
func _fill(r: Rect2, ratio: float, left: bool, stops: Array) -> void:
	ratio = clampf(ratio, 0.0, 1.0)
	if ratio <= 0.0:
		return
	for k in stops.size() - 1:
		var a0: float = stops[k][0]
		var a1: float = minf(stops[k + 1][0], ratio)
		if a1 <= a0:
			break
		var c0: Color = stops[k][1]
		var c1: Color = c0.lerp(stops[k + 1][1], (a1 - a0) / maxf(0.0001, stops[k + 1][0] - a0))
		var xa := r.position.x + r.size.x * (a0 if left else 1.0 - a0)
		var xb := r.position.x + r.size.x * (a1 if left else 1.0 - a1)
		var y0 := r.position.y
		var y1 := r.position.y + r.size.y
		draw_polygon(PackedVector2Array([Vector2(xa, y0), Vector2(xb, y0), Vector2(xb, y1), Vector2(xa, y1)]),
			PackedColorArray([c0, c1, c1, c0]))


func _vs() -> void:
	var sz := UiArt.frame_size(UiArt.IMG_FAIR, 10) * 2.0
	UiArt.frame(self, UiArt.IMG_FAIR, 10, Vector2(400 - sz.x / 2.0, 9), 2.0, Color.WHITE, false)


## 右下角计时器：分′秒″百分秒（录像里的格式），最后 10 秒数字闪红（估）。
func _timer() -> void:
	if battle.mode == "training":
		return
	var ms: float = maxf(0.0, battle.timer_ms)
	var cs := int(ceil(ms / 10.0))
	var m := cs / 6000
	var sec := (cs / 100) % 60
	var glyphs := [m % 10, 10, sec / 10, sec % 10, 11, (cs % 100) / 10, cs % 10]
	var bg := UiArt.frame_size(UiArt.IMG_TIME, 12)
	var top := BAR_Y - bg.y - 2.0
	UiArt.frame(self, UiArt.IMG_TIME, 12, Vector2(800 - bg.x, top), 1.0, Color.WHITE, false)
	# 数字按等宽格排（格宽 = 0~9 最宽者，数字在格内居中）：原版数字图宽度不一（“1”较窄），
	# 按实际宽度右对齐时百分秒每帧变化会带着整串左右抖
	var w := 0.0
	for g in glyphs:
		w += _cell_w(g)
	var col := Color(1, 0.45, 0.4) if ms <= 10000.0 and int(ms) % 1000 < 500 else Color.WHITE
	var x := 794.0 - w
	for g in glyphs:
		var cw := _cell_w(g)
		UiArt.frame(self, UiArt.IMG_TIME, g, Vector2(roundf(x + (cw - _glyph_w(g)) / 2.0), top + 3), 1.0, col)
		x += cw


var _digit_w := -1.0


func _cell_w(g: int) -> float:
	if g >= 10:
		return _glyph_w(g)
	if _digit_w < 0.0:
		for d in 10:
			_digit_w = maxf(_digit_w, _glyph_w(d))
	return _digit_w


func _glyph_w(g: int) -> float:
	var f := Res.frame(UiArt.IMG_TIME, g)
	if f.is_empty():
		return 0.0
	return (f["region"] as Rect2).size.x + (f["offset"] as Vector2).x + (3.0 if g >= 10 else 0.0)


## 连击提示：P1 在右侧（录像位置），双人模式 P2 在左侧镜像。
func _combo() -> void:
	for i in 2:
		if i == 1 and not battle.mode in ["pvp", "netplay"]:
			continue
		var st: Dictionary = _cmb[i]
		var hits := int(st.get("hits", 0))
		if hits < 2:
			continue
		var end := float(st.get("end", -1.0))
		var a := 1.0 if end < 0.0 else clampf((COMBO_HOLD - end) / 0.4, 0.0, 1.0)
		var col := Color(1, 1, 1, a)
		var right := i == 0
		var edge := 785.0 if right else 15.0
		var tier: Array = COMBO_TIERS[-1]
		for t in COMBO_TIERS:
			if hits >= t[0]:
				tier = t
				break
		# 第 1 行：N连击数!
		var sc := 1.0 + float(st.get("pop", 0.0)) * 0.45
		var dw := _digits_w(str(hits), int(tier[1]), sc)
		var lw := UiArt.frame_size(UiArt.IMG_COMBO, int(tier[2])).x
		var x := edge - dw - 4.0 - lw if right else edge
		var y := 236.0
		UiArt.number(self, UiArt.IMG_COMBO, int(tier[1]), hits, Vector2(x, y + 27.0 * (1.0 - sc)), -1, sc, col, 0.0)
		UiArt.frame(self, UiArt.IMG_COMBO, int(tier[2]), Vector2(x + dw + 4.0, y + 8), 1.0, col, false)
		# 第 2 行：总计 X%（占对手最大 HP 的比例）
		var pct := int(floor(float(st.get("pct", 0.0))))
		var pw := _digits_w(str(pct), 64, 1.0)
		var green := Color("#8cff3c", a)
		var x2 := edge - pw - 16.0 if right else edge + 44.0
		_t(Vector2(x2 - 44.0, 288), "总计", 17, green)
		UiArt.number(self, UiArt.IMG_COMBO, 64, pct, Vector2(x2, 272), -1, 1.0, col, 0.0)
		_t(Vector2(x2 + pw + 1.0, 288), "%", 17, green)
		# 第 3 行：连击结束后显示总伤害
		if end >= 0.0:
			var dmg := int(st.get("dmg", 0))
			var tw := UiArt.frame_size(UiArt.IMG_COMBO, 98).x
			var nw := _digits_w(str(dmg), 88, 1.0)
			var x3 := edge - tw - 6.0 - nw if right else edge
			UiArt.frame(self, UiArt.IMG_COMBO, 98, Vector2(x3, 312), 1.0, col, false)
			UiArt.number(self, UiArt.IMG_COMBO, 88, dmg, Vector2(x3 + tw + 6.0, 311), -1, 1.0, col, 0.0)


func _digits_w(s: String, zero: int, sc: float) -> float:
	var w := 0.0
	for ch in s:
		w += UiArt.frame_size(UiArt.IMG_COMBO, zero + int(ch)).x * sc
	return w


# ------------------------------------------------------------------ 底部（P1）
func _bottom() -> void:
	var idx: int = battle.view_idx   # 本机玩家（联机加入方 = P2）
	var c: DnfCharacter = battle.players[idx]
	var base := Vector2(0, BAR_Y)
	UiArt.frame(self, UiArt.IMG_HUD, 0, base, 1.0, Color.WHITE, false)
	UiArt.frame_part(self, UiArt.IMG_HUD, 1, base + ORB_HP, c.hp / maxf(1.0, c.hp_max))
	UiArt.frame_part(self, UiArt.IMG_HUD, 2, base + ORB_MP, c.mp / maxf(1.0, c.mp_max))
	# 球内百分比（录像里的“80.1%”）
	_t(base + ORB_HP + Vector2(0, 33), "%.1f%%" % (c.hp / maxf(1.0, c.hp_max) * 100.0), 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_t(base + ORB_MP + Vector2(0, 33), "%.1f%%" % (c.mp / maxf(1.0, c.mp_max) * 100.0), 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 56)
	_bottom_info(c, base)
	_dial(base)
	_buff_slots(c, base)
	if battle.player_sources[idx].is_empty():
		return
	var slots: Array = battle.slots[idx]
	for k in mini(slots.size(), battle.slot_count(idx)):
		var r := Rect2(base + Vector2(SLOT_X + (k % 6) * SLOT_DX, SLOT_Y[k / 6]), Vector2(SLOT_SIZE, SLOT_SIZE))
		_slot(c, slots[k], r, battle.slot_key_name(idx, k), battle.slot_keycode(idx, k))


## 短框“Lv60”；长条：原版绿色经验条按决斗经验进度裁切，职业名与段位进度文字压在上面（没有记录时空条）。
func _bottom_info(c: DnfCharacter, base: Vector2) -> void:
	_t(base + LV_BOX.position + Vector2(0, 12), "Lv%d" % c.level, 12, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, LV_BOX.size.x)
	if _exp.is_empty():
		_exp = Records.progress(c.cid)
	var k := clampf(float(_exp[0]) / maxf(1.0, float(_exp[1])), 0.0, 1.0)
	if k > 0.0:
		UiArt.frame_part(self, UiArt.IMG_HUD, 4, base + EXP_BAR, k, false)
	var info: Dictionary = Data.classes.get(c.cid, {})
	var r := Records.cls(c.cid)
	var label := "%s  %s %d%%" % [info.get("name", c.cid), Records.rank_name(int(r["rank"]), int(r["title"])), int(k * 100.0)]
	_t(base + EXP_TEXT.position + Vector2(0, 15), label, 12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, EXP_TEXT.size.x)


## 中间圆盘：5 个原版菜单按钮（灰色禁用态，对战里不能开菜单，只作装饰）；“SP”框：本场 P1 最高连击。
func _dial(base: Vector2) -> void:
	for k in DIAL.size():
		var sz := UiArt.frame_size(UiArt.IMG_HUD, DIAL_ICONS[k])
		UiArt.frame(self, UiArt.IMG_HUD, DIAL_ICONS[k], (base + DIAL[k] - sz / 2.0).round(), 1.0, Color.WHITE, false)
	_t(base + SP_BOX.position + Vector2(0, 11), str(_max_combo[0]), 12, Color("#ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, SP_BOX.size.x)


## 左侧 6 格：增益 / 异常状态。技能图标（找不到则用原版属性升降图标或两字名）+ 已过时间遮罩 + 剩余秒数 + 层数；减益红框。
func _buff_slots(c: DnfCharacter, base: Vector2) -> void:
	var list: Array = c.status.hud_entries()
	for k in mini(6, list.size()):
		var e: Dictionary = list[k]
		var r := Rect2(base + Vector2(ITEM_X + k * SLOT_DX, SLOT_Y[0]), Vector2(SLOT_SIZE, SLOT_SIZE))
		_buff_icon(e, r)
		var ms := float(e["ms"])
		if ms <= DnfStatus.HUD_PERMANENT_MS:
			var done := clampf(1.0 - ms / maxf(1.0, float(e["total"])), 0.0, 1.0)
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * done)), Color(0, 0, 0, 0.55))
			UiArt.number(self, UiArt.IMG_WHITE, 0, int(ceil(ms / 1000.0)), r.position + Vector2(r.size.x / 2.0, 9), 0, 0.9)
		if int(e["stacks"]) > 1:
			_t(r.position + Vector2(0, r.size.y - 1), str(e["stacks"]), 12, Color("#ffe066"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 1)
		if bool(e["debuff"]):
			draw_rect(r.grow(-0.5), Color("#e04040"), false, 1.0)


func _buff_icon(e: Dictionary, r: Rect2) -> void:
	var key := String(e["key"])
	if e["kind"] == "status":
		var st: Array = STATUS_TEXT.get(key, [key.substr(0, 2), "#ffffff"])
		draw_rect(r, Color("#1a1420"))
		_t(r.position + Vector2(0, 29), st[0], 12, Color(st[1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)   # 下半格，上半留给剩余秒数
		return
	var sk := _buff_skill(key)
	if not sk.is_empty() and UiArt.skill_icon(self, sk, r.position, r.size.x):
		return
	var f := Res.frame(IMG_STATUS, _generic_icon(e["deltas"]))
	draw_rect(r, Color("#1a1420"))
	if not f.is_empty():
		var fr: Rect2 = f["region"]
		draw_texture_rect_region(f["tex"], Rect2((r.position + (r.size - fr.size) / 2.0).round(), fr.size), fr)


## buff key → 技能数据：去掉 buff_ / debuff_ 等前后缀，依次在自己和对手的技能里找（reckless_stack → reckless，buff_lb_risingcut → risingcut）。
func _buff_skill(key: String) -> Dictionary:
	if _icon_cache.has(key):
		return _icon_cache[key]
	var parts := key.trim_prefix("_").split("_", false)
	var found := {}
	for n in range(parts.size(), 0, -1):          # 长的优先
		for a in parts.size() - n + 1:
			var cand := "_".join(parts.slice(a, a + n))
			for p in battle.players:
				var s: DnfSkill = p.skill(cand)
				if s != null and s.data.get("icon") is Array:
					found = s.data
					break
			if not found.is_empty():
				break
		if not found.is_empty():
			break
	_icon_cache[key] = found
	return found


## 找不到技能图标时按效果选原版属性升降图标（status_icon：1/5 物攻、2/6 魔攻、3/7 防御、4/8 速度，↑/↓）。
static func _generic_icon(deltas: Dictionary) -> int:
	for k in deltas:
		var v = deltas[k]
		if v is bool:
			continue
		var up := float(v) > 1.0 if String(k).ends_with("_rate") else float(v) > 0.0
		var ks := String(k)
		if ks.begins_with("phys_atk"):
			return 1 if up else 5
		if ks.begins_with("mag_atk"):
			return 2 if up else 6
		if ks.contains("def"):
			return 3 if up else 7
		if ks.ends_with("_rate"):
			return 4 if up else 8
	return 1


## 快捷栏格子：图标（MP 不足灰色）+ 冷却遮罩 + 键名（原版红底角标 interface/keyshortcut，查不到的键回退小字）。
func _slot(c: DnfCharacter, key: String, r: Rect2, label: String, keycode := 0) -> void:
	var s: DnfSkill = c.skill(key)
	if s == null:
		return
	var ready := s.cooldown_ms <= 0.0 and c.mp >= s.mp_cost()
	if not UiArt.skill_icon(self, s.data, r.position, r.size.x, not ready and s.cooldown_ms <= 0.0):
		draw_rect(r, Color("#3a4a6a"))
		_t(r.position + Vector2(0, 20), String(s.data.get("name", s.key)).substr(0, 2), 11, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var cd := s.cool_ms()
	var cooling := s.cooldown_ms > 0.0 and cd > 0.0
	var sid := s.get_instance_id()
	if _cd_prev.get(sid, false) and not cooling:   # 冷却刚结束：闪一下白光
		_cd_flash[sid] = _time
	_cd_prev[sid] = cooling
	if cooling:
		var k := clampf(s.cooldown_ms / cd, 0.0, 1.0)
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y * k)), Color(0, 0, 0, 0.6))
		# 倒计时：格子中央的白色点阵字 + 黑描边（大格 24 号、两位数以内；小格 / 三位数 12 号）
		var secs := int(ceil(s.cooldown_ms / 1000.0))
		var sz := 24 if r.size.x >= 28.0 and secs < 100 else 12
		UiKit.text(self, Vector2(r.position.x, r.position.y + (r.size.y - sz) / 2.0 - 1.0), str(secs), "body", sz,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 2)
	elif c.mp < s.mp_cost():   # MP 不足：灰色图标 + 右上角蓝色“MP”标记（和冷却区分）
		_mp_tag(r)
	var fe := _time - float(_cd_flash.get(sid, -100.0))
	if fe >= 0.0 and fe < CD_FLASH:
		draw_rect(r, Color(1, 1, 1, 0.7 * (1.0 - fe / CD_FLASH)))
	if keycode != 0 and UiKit.key_badge(self, r.position, keycode, r.size.x):
		return
	if label != "":
		_t(r.position + Vector2(1, 9), label, 9, Color("#9fe0ff"))


const CD_FLASH := 0.2                 # 冷却结束白光时长（秒）
var _cd_prev := {}                    # 技能实例 id -> 上一帧是否在冷却
var _cd_flash := {}                   # 技能实例 id -> 冷却结束的时刻（_time）


func _mp_tag(r: Rect2) -> void:
	var f := UiKit.font_for(12)
	var w := UiKit.text_width("MP", 12)
	var base := Vector2(r.end.x - w - 1.0, r.position.y + f.get_ascent(12) - 1.0)
	draw_string_outline(f, base, "MP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0, 0, 0, 0.9))
	draw_string(f, base, "MP", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#5fb4ff"))


## 双人时 P2 的快捷栏（右上小图标）。
func _mini_slots(idx: int, at: Vector2) -> void:
	var c: DnfCharacter = battle.players[idx]
	var slots: Array = battle.slots[idx]
	for k in mini(slots.size(), battle.slot_count(idx)):
		_slot(c, slots[k], Rect2(at + Vector2(k * 22.0, 0), Vector2(20, 20)), "")


func _awakening() -> void:
	if _awk_t <= 0.0:
		return
	var a := clampf(minf(_awk_t, 1.2 - _awk_t) * 4.0, 0.0, 1.0)
	draw_rect(Rect2(0, 0, 800, 600), Color(0, 0, 0, 0.45 * a))
	UiArt.skill_icon(self, _awk_skill, Vector2(400 - 24, 230), 48)
	_t(Vector2(0, 310), _awk_name, 30, Color(1, 0.9, 0.5, a), HORIZONTAL_ALIGNMENT_CENTER, 800)


## 开场倒计时：按原版 pvpstartcount.ani 逐帧播放（每帧 delay / IMAGE_RATE 缩放 / RGBA 透明度，INTERPOLATION 时向下一帧插值）。
## ani 坐标是 640×480 时代的屏幕坐标（pos (−320,−200) + 帧偏移），整体平移 (80, 60) 居中到 800×600；缩放以图片中心为轴。
const START_ORIGIN := Vector2(400, 260)


func _countdown() -> void:
	var t: float = battle.countdown_ms
	var a: Dictionary = battle.start_ani
	if t < 0.0 or a.is_empty():
		return
	var frames: Array = a.get("frames", [])
	var img := String(a.get("images", [""])[0])
	var acc := 0.0
	for k in frames.size():
		var f: Dictionary = frames[k]
		var d := float(f.get("delay", 0))
		if t < acc + d or k == frames.size() - 1:
			var u := clampf((t - acc) / maxf(1.0, d), 0.0, 1.0)
			var rate := _ani_rate(f)
			var alpha := _ani_alpha(f)
			if int(f.get("interp", 0)) == 1 and k + 1 < frames.size():
				rate = lerpf(rate, _ani_rate(frames[k + 1]), u)
				alpha = lerpf(alpha, _ani_alpha(frames[k + 1]), u)
			var idx := int((f.get("img", [0, 0]) as Array)[1])
			var fr := Res.frame(img, idx)
			if fr.is_empty():
				return
			var r: Rect2 = fr["region"]
			var pos: Array = f.get("pos", [-320, -200])
			var at: Vector2 = START_ORIGIN + Vector2(float(pos[0]), float(pos[1])) + (fr["offset"] as Vector2)
			var c := at + r.size / 2.0
			draw_texture_rect_region(fr["tex"], Rect2(c - r.size * rate / 2.0, r.size * rate), r, Color(1, 1, 1, alpha))
			return
		acc += d


static func _ani_rate(f: Dictionary) -> float:
	var r = f.get("rate")
	return float(r[0]) if r is Array else 1.0


static func _ani_alpha(f: Dictionary) -> float:
	var c = f.get("rgba")
	return float(c[3]) / 255.0 if c is Array else 1.0


## 回合横幅（美术字）：胜负用原版 interface2/pvp/pvp_result 64~73（胜利!! / 平局 / 失败 / 红队胜!! / 蓝队胜!!，偶数正常、奇数发光剪影）；
## 客户端没有的“第 N 局 / 时间到!!! / 练习场”用 ui_gen/banner（tools/build_ui_gen.py 仿原版开场倒计时的金色字生成）。
## 出场仿原版倒计时：0.2 秒从 3 倍缩到 1 倍并淡入，随后叠白色剪影 1.3 倍闪 60ms。
const BANNER_GEN := "ui_gen/banner"
const BANNER_RESULT := "interface2/pvp/pvp_result/pvp_result"
var _banner_key := ""
var _banner_t := 0.0


func _center_text() -> void:
	_countdown()
	var key := String(battle.banner)
	if key != _banner_key:
		_banner_key = key
		_banner_t = 0.0
	if key == "":
		return
	var art := _banner_art(key)
	if art.is_empty():
		return
	var img: String = art[0]
	var idx: int = art[1]
	var sz := UiKit.size_of(img, idx)
	var k := clampf(_banner_t / 0.2, 0.0, 1.0)
	var sc := lerpf(3.0, 1.0, k)
	var c := Vector2(400, 270)
	UiKit.put(self, img, idx, c - sz * sc / 2.0, sc, Color(1, 1, 1, k))
	if _banner_t >= 0.23 and _banner_t < 0.29:   # 原版：缩放完成 30ms 后白色剪影 1.3 倍闪 30ms（这里放宽到 60ms）
		var gs := UiKit.size_of(img, idx + 1) * 1.3
		UiKit.put(self, img, idx + 1, c - gs / 2.0, 1.3)


## 横幅 → [图集, 正常帧]（闪光帧 = 正常帧 + 1）。
func _banner_art(key: String) -> Array:
	match key:
		"round":
			return [BANNER_GEN, 2 * (clampi(battle.round_no, 1, 3) - 1)]
		"timeup":
			return [BANNER_GEN, 6]
		"practice":
			return [BANNER_GEN, 8]
		"result":
			var w: int = battle.winner
			if w < 0:
				return [BANNER_RESULT, 66]                    # 平局
			if battle.mode == "pvp":
				return [BANNER_RESULT, 72 if w == 0 else 70]  # P1 = 蓝队，P2 = 红队（与顶部血条一致）
			return [BANNER_RESULT, 64 if w == 0 else 68]      # 人机：玩家视角 胜利!! / 失败
	return []


## 练习场说明（DESIGN.md §6.10）：右上信息框 + 12 号字。
func _training() -> void:
	var p: DnfCharacter = battle.players[0]
	var st := p.state_name()
	if p.cur_skill != null:
		st += " · " + String(p.cur_skill.data.get("name", p.cur_skill.key)).replace(" ", "")
	var lines := [
		["F1 判定框   F2 暂停   F3 单帧", "body"],
		["F4 复位   F5 木桩：%s" % battle.DUMMY_NAMES[battle.dummy_mode], "body"],
		["F6 重置冷却 / HP / MP", "body"],
		["F7 重载 physics.json", "body"],
		["P1  %s" % st, "hint"],
		["木桩  %s" % battle.players[1].state_name(), "hint"],
	]
	var box := Rect2(800 - 16 - 232, 64, 232, 16 + lines.size() * 16)
	UiKit.info_box(self, box)
	for k in lines.size():
		UiKit.text(self, box.position + Vector2(12, 8 + k * 16), lines[k][0], lines[k][1], 12)
	if battle.training_pause:
		UiKit.text(self, Vector2(0, 224), "暂停（F2 继续，F3 单帧）", "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, 800)


## 暂停（DESIGN.md §6.7）：压暗 + 320×300 主窗口 + 文字行选中高亮；操作提示放在窗口底边内，不压 HUD。
func _pause() -> void:
	UiKit.fade(self, 0.6)
	if battle.pause_page == "movelist":
		_movelist()
		return
	var c := UiKit.window(self, Rect2(240, 140, 320, 300), "暂停")
	var items: Array = battle.pause_items()
	for k in items.size():
		var y := c.position.y + 10 + k * 48
		var focused: bool = k == battle.pause_idx
		if focused:
			UiKit.highlight(self, Rect2(c.position.x + 10, y - 4, c.size.x - 20, 40), _time)
		UiKit.text(self, Vector2(c.position.x, y + 10), items[k], "accent" if focused else "body", 12, HORIZONTAL_ALIGNMENT_CENTER, c.size.x)
	UiKit.hint_bar(self, [[["↑", "↓"], "选择"], [["X"], "确认"], [["Esc"], "继续"]], c.end.y - 8)


## 暂停里的出招表：与主菜单出招表同一视图（MovelistView），提示条在窗口下方。
func _movelist() -> void:
	var v: MovelistView = battle.pause_movelist
	if v == null:
		return
	v.draw(self, Vector2((800.0 - MovelistView.total_width()) / 2.0, 70), _time)
	UiKit.hint_bar(self, [[["↑", "↓"], "选择技能"], [["←", "→"], "切换职业"], [["C"], "返回"]], 462)
