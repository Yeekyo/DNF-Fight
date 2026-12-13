extends "res://scripts/ui/screen_base.gd"
## 出招表（主菜单进入，DESIGN.md §6.5）：大厅背景压暗 + MovelistView（左原版技能列表窗、右技能详情窗）。
## ↑↓ 选技能  ←→ 切职业  确认 / 返回 关闭。

var back_to := "menu"
var view: MovelistView


func setup(params: Dictionary) -> void:
	view = MovelistView.new(params.get("char", Data.class_order[0]))
	back_to = params.get("back", "menu")


func _ready() -> void:
	super._ready()
	if view == null:
		view = MovelistView.new()
	hints = [[["↑", "↓"], "选择技能"], [["←", "→"], "切换职业"], [["C"], "返回"]]


func _process(d: float) -> void:
	t += 1
	time += d
	if view.handle_input() == "close":
		Game.goto(back_to)
		return
	queue_redraw()


func draw_screen() -> void:
	UiKit.lobby_bg(self, false)
	UiKit.fade(self, 0.55)   # 卡恩立绘被列表窗挡住大半，压暗做底
	view.draw(self, Vector2((800.0 - MovelistView.total_width()) / 2.0, 70), time)
	UiKit.title_text(self, Vector2(0, 30), "出招表 · 公平决斗场", 24, HORIZONTAL_ALIGNMENT_CENTER, 800)
