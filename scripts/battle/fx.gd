extends Node2D
## Visual-only effects in world space: hit sparks, damage numbers (original gold digits), short texts, blink flashes.

var items: Array = []


func spawn(kind: String, pos: Vector2, col := Color.WHITE, text := "", big := false) -> void:
	var life := 18
	match kind:
		"number": life = 50
		"text": life = 45
		"shock": life = 20
		"img": life = 40
	items.append({"k": kind, "p": pos, "c": col, "s": text, "t": 0, "life": life, "big": big, "seed": randf() * TAU})


func _process(_d: float) -> void:
	for it in items:
		it["t"] += 1
	items = items.filter(func(it): return it["t"] < it["life"])
	queue_redraw()


func _draw() -> void:
	var font := Data.ui_font()
	for it in items:
		var t: float = it["t"]
		var a: float = 1.0 - t / it["life"]
		var p: Vector2 = it["p"]
		var c: Color = it["c"]
		match it["k"]:
			"spark", "hit", "heavy", "ice", "fire", "thunder", "magic":
				var n := 10 if it["k"] == "heavy" else 7
				var r := 6.0 + t * (3.2 if it["k"] == "heavy" else 2.2)
				for i in n:
					var ang: float = it["seed"] + TAU * i / n
					var d := Vector2(cos(ang), sin(ang))
					draw_line(p + d * r * 0.4, p + d * r, Color(c, a), 3)
				draw_circle(p, max(1.0, 10.0 - t), Color(1, 1, 1, a))
			"shock":
				var r2 := 10.0 + t * 6
				draw_arc(p, r2, 0, TAU, 24, Color(c, a), 3)
			"blink":
				draw_circle(p, 20 + t * 2, Color(c, 0.5 * a))
			"number":
				# 原版金色伤害数字（interface/digit/gold，第 1~10 帧 = 0~9）；大伤害放大，向上飘
				var sc := 1.35 if it["big"] else 1.0
				sc *= 1.0 + maxf(0.0, 0.25 - t * 0.04)
				var pos := p + Vector2(0, -t * 1.2)
				UiArt.number(self, UiArt.IMG_GOLD, 1, int(it["s"]), pos, 0, sc, Color(c, a))
			"img":
				# 原版文字图（common/etc/combo：暴击 / 破招 / 背击），弹出后上飘淡出
				var sc2 := 1.0 + maxf(0.0, 0.6 - t * 0.12)
				var fa := clampf((it["life"] - t) / 12.0, 0.0, 1.0)
				var sz := UiArt.frame_size(UiArt.IMG_COMBO, int(it["s"])) * sc2
				UiArt.frame(self, UiArt.IMG_COMBO, int(it["s"]), p + Vector2(-sz.x / 2.0, -t * 0.5 - sz.y / 2.0), sc2, Color(1, 1, 1, fa), false)
			"text":
				var pos2 := p + Vector2(0, -t * 0.6)
				draw_string_outline(font, pos2 + Vector2(-60, 0), it["s"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, 4, Color(0, 0, 0, a))
				draw_string(font, pos2 + Vector2(-60, 0), it["s"], HORIZONTAL_ALIGNMENT_CENTER, 120, 18, Color(c, a))
