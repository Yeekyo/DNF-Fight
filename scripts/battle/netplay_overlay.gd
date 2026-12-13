extends Node2D
## 联机对战的网络提示（DESIGN.md §6.16，代码绘制：原版没有联机界面素材）：
##   - 右上（对手血条下方，本地双人时放 P2 快捷栏的位置）：延迟 + 3 格信号（蓝 = 良好 / 黄 = 一般 / 红 = 差 / 灰 = 断开），
##     下面一行警告色提示“本机 / 对方网络不稳定”；
##   - 等待对方按键超过 200ms：屏幕中央说明框“等待对方…”；
##   - 断流：压暗 + 说明框“连接中断，正在重连… N 秒”（N = 距离判为无效局的剩余秒数）；
##   - 恢复：压暗 + 居中大字“3 / 2 / 1”。

const WAIT_SHOW_MS := 200.0
const IND := Vector2(560, 58)        # 指示区左上（宽 234）

var battle = null
var _t := 0.0


func _process(d: float) -> void:
	_t += d
	queue_redraw()


func _draw() -> void:
	if battle == null or battle.session == null:
		return
	var s: NetSession = battle.session
	var st := s.stats()
	_indicator(st)
	match s.state:
		NetSession.State.RECONNECTING:
			UiKit.fade(self, 0.5)
			var left := maxf(0.0, s.c("reconnect_timeout_ms", 15000.0) - s.outage_ms()) / 1000.0
			var r := Rect2(220, 250, 360, 60)
			UiKit.info_box(self, r)
			UiKit.text(self, r.position + Vector2(0, 12), "连接中断，正在重连… %d 秒" % int(ceil(left)), "warn", 12, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			UiKit.text(self, r.position + Vector2(0, 34), "超时将结束对局（无效局，不计胜负）", "hint", 12, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		NetSession.State.RESUMING:
			UiKit.fade(self, 0.35)
			var n := int(ceil(s.resume_left_ms() / 1000.0))
			UiKit.title_text(self, Vector2(0, 270), str(maxi(1, n)), 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
			UiKit.text(self, Vector2(0, 304), "连接已恢复", "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, 800)
		NetSession.State.PLAYING:
			if battle.net != null and battle.net.waiting_ms > WAIT_SHOW_MS:
				var r := Rect2(300, 262, 200, 40)
				UiKit.info_box(self, r)
				var dots := ".".repeat(1 + int(_t * 3.0) % 3)
				var what := "等待对方" if s.remote_started() else "等待对方载入"
				UiKit.text(self, r.position + Vector2(0, 12), what + dots, "accent", 12, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _indicator(st: Dictionary) -> void:
	var lvl: int = st["signal"]
	var col: Color = [Color("#7a7a7a"), Color("#ff6650"), Color("#ffd24a"), Color("#5fb4ff")][lvl]
	var bx := IND.x + 234.0 - 22.0
	for k in 3:   # 信号格：高度 4 / 7 / 10（代码绘制）
		var h := 4.0 + k * 3.0
		var r := Rect2(bx + k * 7.0, IND.y + 12.0 - h, 5.0, h)
		draw_rect(r.grow(1), Color(0, 0, 0, 0.8))
		draw_rect(r, col if lvl > k else Color(0.25, 0.25, 0.25, 0.9))
	var txt := "断开" if lvl == 0 else "延迟 %d ms" % int(st["rtt"])
	UiKit.text(self, Vector2(IND.x, IND.y), txt, "body", 12, HORIZONTAL_ALIGNMENT_RIGHT, 234.0 - 28.0)
	var u: String = st.get("unstable", "")
	if u != "":
		var msg: String = {"local": "本机网络不稳定", "remote": "对方网络不稳定", "both": "网络不稳定"}.get(u, "")
		UiKit.text(self, Vector2(IND.x, IND.y + 16), msg, "warn", 12, HORIZONTAL_ALIGNMENT_RIGHT, 234.0)
