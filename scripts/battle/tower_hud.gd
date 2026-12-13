extends "res://scripts/battle/hud.gd"
## 死亡之塔 HUD（DESIGN.md §6.15）：在对战 HUD 基础上——
##   顶部中间：原 VS 位置改为“第 N 层”金字 + “剩余 N”（活着的敌人 + 随机预算还能出的）；
##   右上：当前目标（最近被玩家打中的敌人，否则最近的敌人）的血条，名字用 APC 原名 + 原等级 / 怪物名 + Lv50，怪物头像用 monster/monsterface；本层没有敌人时不画；
##   右下计时器：本次挑战累计战斗用时（正计时，不闪红）。


## 怪物倒下后会被世界释放；HUD 在空闲帧绘制，可能早于战斗换目标，先把失效的目标换回玩家。
func _process(delta: float) -> void:
	if battle != null and battle.players.size() == 2 and not is_instance_valid(battle.players[1]):
		battle.players[1] = battle.players[0]
	super._process(delta)


func _top(i: int) -> void:
	if i == 1 and (battle.players[1] == battle.players[0] or not is_instance_valid(battle.players[1])):
		return
	super._top(i)
	var c = battle.players[i]
	if i == 1 and c.has_meta("tower_mob_face"):   # 怪物没有职业立绘：头像框画原版 monster/monsterface（.mob [face image]，24×24 放大 1.5 倍）
		var face := Rect2(800 - 6 - 44, 6, 44, 40)
		draw_rect(face, Color(0, 0, 0, 0.85))
		var sz := UiArt.frame_size(IMG_MOB_FACE, int(c.get_meta("tower_mob_face"))) * 1.5
		UiArt.frame(self, IMG_MOB_FACE, int(c.get_meta("tower_mob_face")), (face.get_center() - sz / 2.0).round(), 1.5, Color.WHITE, false)
		draw_rect(face.grow(1), TEAM[1][1], false, 2)


const IMG_MOB_FACE := "monster/monsterface"


func _vs() -> void:
	UiKit.title_text(self, Vector2(300, 6), "第 %d 层" % int(battle.floor_no), 24, HORIZONTAL_ALIGNMENT_CENTER, 200)
	var n: int = battle.remaining_count()
	var s := "剩余 %d" % n if battle.tphase in ["fight", "dialog", "loading"] else "通关"
	UiKit.text(self, Vector2(300, 34), s, "accent" if n > 0 else "body", 12, HORIZONTAL_ALIGNMENT_CENTER, 200)


func _timer() -> void:
	var ms: float = maxf(0.0, battle.run.total_ms)
	var cs := int(ms / 10.0)
	var m := mini(cs / 6000, 9)
	var sec := (cs / 100) % 60
	var glyphs := [m % 10, 10, sec / 10, sec % 10, 11, (cs % 100) / 10, cs % 10]
	var bg := UiArt.frame_size(UiArt.IMG_TIME, 12)
	var top := BAR_Y - bg.y - 2.0
	UiArt.frame(self, UiArt.IMG_TIME, 12, Vector2(800 - bg.x, top), 1.0, Color.WHITE, false)
	var w := 0.0
	for g in glyphs:
		w += _cell_w(g)
	var x := 794.0 - w
	for g in glyphs:
		var cw := _cell_w(g)
		UiArt.frame(self, UiArt.IMG_TIME, g, Vector2(roundf(x + (cw - _glyph_w(g)) / 2.0), top + 3), 1.0, Color.WHITE)
		x += cw
