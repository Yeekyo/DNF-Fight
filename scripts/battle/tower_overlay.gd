extends Node2D
## 死亡之塔画面层（DESIGN.md §6.15，画在 HUD 之上）：
##   加载画面：原版塔底图 map/cutscene/towerofdeath（800×600）+ 楼层剧情图 interface/towersstoryimage/<名>（按原版画布偏移，
##            第 1 帧是发光版，加色闪一下）+ 24 号金字“死亡之塔 第 N 层”；没有剧情图的层只写层数。前后 0.3 秒黑场淡入淡出。
##   对话框：原版 interface/npc_dialog_ui 第 0 帧（618×165）放在底部 HUD 上方；左侧头像——死神 = npc_dialog_face 第 43 帧，
##            APC = apcdialogface（etc/dialogwindowimageindex.etc 的帧号；没有头像的 APC 用职业头像代替）；名字金字 + 台词逐字显示。
##   通关：24 号金字“第 N 层 通关”+ 回复提示；有下一层时右侧楼梯处画“上楼 ▶”提示。
##   换层：黑场淡出。

const CUT := "map/cutscene/towerofdeath"
const DLG_UI := "interface/npc_dialog_ui"
const NPC_FACE := "interface/npc_dialog_face"
const APC_FACE := "interface/apcdialogface"
const DEATH_FACE := 43
const DLG := Rect2(91, 315, 618, 165)
const CHARS_PER_SEC := 30.0

var battle
var _t := 0.0


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	if battle == null or battle.tphase == "":
		return
	match String(battle.tphase):
		"loading":
			_loading()
		"dialog":
			_dialog()
		"clear":
			_clear()
			_dialog()
		"fade":
			_clear()
			var fade: float = float(battle.tcfg.get("fade_ms", 300))
			UiKit.fade(self, clampf(float(battle.tphase_ms) / fade, 0.0, 1.0))


func _loading() -> void:
	draw_rect(Rect2(0, 0, 800, 600), Color.BLACK)
	UiKit.put(self, CUT, 0, Vector2.ZERO)
	var n: int = battle.floor_no
	var story := String(battle.floor_def.get("story", ""))
	if story != "":
		UiKit.put(self, story, 0, Vector2.ZERO, 1.0, Color.WHITE, true)
		var g := clampf(1.0 - absf(float(battle.tphase_ms) - 500.0) / 300.0, 0.0, 1.0)   # 0.2~0.8 秒发光版闪一下
		if g > 0.0:
			UiKit.put(self, story, 1, Vector2.ZERO, 1.0, Color(1, 1, 1, g * 0.6), true)
		UiKit.title_text(self, Vector2(0, 470), "死亡之塔  第 %d 层" % n, 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	else:
		UiKit.title_text(self, Vector2(0, 230), "死亡之塔  第 %d 层" % n, 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
	var total: float = float(battle.tcfg.get("loading_ms", 1800))
	var ms: float = float(battle.tphase_ms)
	var a := maxf(1.0 - ms / 300.0, (ms - (total - 300.0)) / 300.0)
	if a > 0.0:
		UiKit.fade(self, clampf(a, 0.0, 1.0))


func _dialog() -> void:
	var lines: Array = battle.dialog_lines
	var i: int = battle.dialog_i
	if i >= lines.size():
		return
	var line: Dictionary = lines[i]
	var sp := int(line.get("speaker", -1))
	UiKit.put(self, DLG_UI, 0, DLG.position, 1.0, Color(1, 1, 1, 0.92))
	var name := "死神"
	var face_r := Rect2(DLG.position + Vector2(8, -40), Vector2(170, 200))
	if sp < 0:
		_face(NPC_FACE, DEATH_FACE, face_r)
	else:
		var apc = _apc_of(sp)
		name = String(battle.run.pool.get(str(sp), {}).get("name", "???"))
		var fi := int(battle.run.pool.get(str(sp), {}).get("face", -1))
		if fi >= 0:
			_face(APC_FACE, fi, face_r)
		elif apc != null:
			UiArt.portrait_head(self, Data.classes.get(apc.cid, {}), Rect2(DLG.position + Vector2(24, 30), Vector2(120, 110)))
	var tx := DLG.position + Vector2(190, 22)
	UiKit.title_text(self, tx, name, 12)
	var text := String(line.get("text", ""))
	var shown := mini(text.length(), int(float(battle.dialog_ms) / 1000.0 * CHARS_PER_SEC) + 1)
	UiKit.paragraph(self, Rect2(tx + Vector2(0, 24), Vector2(400, 100)), text.substr(0, shown), "body", 12, 18.0)
	UiKit.text(self, DLG.end - Vector2(150, 24), "[X] 下一句", "hint", 12, HORIZONTAL_ALIGNMENT_RIGHT, 140)


## 头像按画布高度缩到框内，脚底对齐对话框下沿。
func _face(img: String, idx: int, r: Rect2) -> void:
	var sz := UiKit.size_of(img, idx)
	if sz.x <= 1.0:
		return
	var sc := minf(1.0, minf(r.size.x / sz.x, r.size.y / sz.y))
	UiKit.put(self, img, idx, Vector2(r.position.x + (r.size.x - sz.x * sc) / 2.0, r.end.y - sz.y * sc), sc)


func _apc_of(id: int):
	for c in battle.enemies:
		if is_instance_valid(c) and c.get_meta("tower_apc", -1) == id:
			return c
	return null


func _clear() -> void:
	var k := clampf(float(battle.tphase_ms) / 200.0, 0.0, 1.0) if battle.tphase == "clear" else 1.0
	var sc := lerpf(2.0, 1.0, k)
	var s := "第 %d 层  通关" % int(battle.floor_no)
	UiKit.title_text(self, Vector2(400 - 200 * sc, 120), s, 24, HORIZONTAL_ALIGNMENT_CENTER, 400 * sc)
	if battle.recover_msg != "":
		UiKit.text(self, Vector2(0, 156), battle.recover_msg, "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, 800)
	if battle.run.next_open(battle.floor_no) >= 0:
		# 出口提示：右侧楼梯（世界坐标 → 屏幕），超出屏幕时贴右边缘
		var wx: float = battle.exit_x() + battle.world.position.x
		var x := clampf(wx - 60.0, 560.0, 740.0)
		var y := 250.0 + sin(_t * 5.0) * 4.0
		UiKit.title_text(self, Vector2(x, y), "上楼 ▶", 12)
		UiKit.text(self, Vector2(0, 176), "走到右侧楼梯前往第 %d 层" % battle.run.next_open(battle.floor_no), "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, 800)
