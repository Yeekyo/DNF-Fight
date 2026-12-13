extends "res://scripts/ui/screen_base.gd"
## VS 画面（DESIGN.md §6.9）：对战前背景，双方转职立绘从两侧滑入，中间原版 VS 图（interface/pvp/school_pvp_vs），
## 上方地图缩略图，底部原版加载提示条 + 进度条（interface2/loading_dungeon 9 / 1）。
## （客户端的 interface2/cutscene/pvp_versus 只剩 1×1 占位图，无法使用。）

const DURATION := 150          # 帧（60fps 约 2.5 秒）
const TIPS := [
	"倒地时按 C 可以受身蹲伏，蹲伏期间无敌。",
	"对手正在出招时命中会触发破招，硬直更长。",
	"从背后命中会触发背击。",
	"决斗场连击伤害会随本次连击的总伤害递减。",
	"低等级角色没有觉醒，属性也会打折。",
	"Space 键用于指令：剑魂 →+Space 是刀魂之卡赞。",
]

var _tip := ""


func _ready() -> void:
	super._ready()
	hints = [[["X"], "跳过"]]
	_tip = TIPS[randi() % TIPS.size()]
	Sfx.play("ui_ok")


func _process(d: float) -> void:
	t += 1
	time += d
	if t > DURATION or (t > 30 and Inputs.menu("ok")):
		Game.goto("battle")
		return
	queue_redraw()


func draw_screen() -> void:
	UiKit.prep_bg(self)
	var k: float = ease(clampf(t / 22.0, 0.0, 1.0), 0.4)
	for side in 2:
		var cid: String = Game.match_cfg["p1"] if side == 0 else Game.match_cfg["p2"]
		var c: Dictionary = Data.classes[cid]
		var lv := int(Game.match_cfg.get("p%d_level" % (side + 1), 60))
		var cx := lerpf(-250.0, 210.0, k) if side == 0 else lerpf(1050.0, 590.0, k)
		var tint: Color = UiKit.STYLE["blue"] if side == 0 else UiKit.STYLE["red"]
		draw_rect(Rect2(0 if side == 0 else 400, 0, 400, 600), Color(tint, 0.12))
		UiArt.portrait(self, c, Vector2(cx, 520), 470, side == 1)
		var x0 := 20.0 if side == 0 else 420.0
		UiKit.title_text(self, Vector2(x0, 448), c["name"], 24, HORIZONTAL_ALIGNMENT_CENTER, 360)
		UiKit.text(self, Vector2(x0, 478), "Lv%d · %s" % [lv, c["awaken_title"]], "awaken", 12, HORIZONTAL_ALIGNMENT_CENTER, 360)
	if t > 18:
		var s := 1.6 + maxf(0.0, 0.8 - (t - 18) * 0.08)
		var sz := UiArt.frame_size(UiArt.IMG_VS, 0) * s
		if sz == Vector2.ZERO:
			UiKit.title_text(self, Vector2(0, 270), "VS", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
		else:
			UiArt.frame(self, UiArt.IMG_VS, 0, Vector2(400, 290) - sz / 2.0, s, Color.WHITE, false)
	var m := Data.map_def(int(Game.match_cfg["stage"]))
	UiKit.put(self, UiArt.IMG_SMALLMAP, int(m.get("thumb", 0)), Vector2(345, 20))
	# 底部加载提示条 + 进度条（进度按停留时间走）
	var bar := UiKit.size_of(UiKit.LOADING, 9)
	var bp := Vector2(floorf((800 - bar.x) / 2.0), 506)
	UiKit.put(self, UiKit.LOADING, 9, bp)
	UiKit.text(self, bp + Vector2(0, (bar.y - 12) / 2.0), "提示：" + _tip, "body", 12, HORIZONTAL_ALIGNMENT_CENTER, bar.x)
	var pb := UiKit.size_of(UiKit.LOADING, 1)
	var pp := Vector2(floorf((800 - pb.x) / 2.0), bp.y + bar.y + 6)
	draw_rect(Rect2(pp - Vector2(1, 1), pb + Vector2(2, 2)), Color(0, 0, 0, 0.8))
	var ratio := clampf(float(t) / DURATION, 0.0, 1.0)
	var f := Res.frame(UiKit.LOADING, 1)
	if not f.is_empty() and ratio > 0.0:   # 按比例裁切（不压缩）
		var r: Rect2 = f["region"]
		draw_texture_rect_region(f["tex"], Rect2(pp, Vector2(pb.x * ratio, pb.y)), Rect2(r.position, Vector2(r.size.x * ratio, r.size.y)))
