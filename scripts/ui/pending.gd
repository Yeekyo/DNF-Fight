extends "res://scripts/ui/screen_base.gd"
## 占位界面：对战（M2）和动作查看器（M1）接入前，流程走到这里。

var what := ""


func setup(params: Dictionary) -> void:
	what = params.get("what", "")


func _ready() -> void:
	super._ready()
	title = "开发中"
	var c: Dictionary = Game.match_cfg
	if what == "":
		subtitle = "战斗接入在 M2 完成。本次配置：%s vs %s · %s · %s" % [
			Data.classes.get(c["p1"], {}).get("name", "?"), Data.classes.get(c["p2"], {}).get("name", "?"),
			c["mode"], Data.map_def(int(c["stage"])).get("name", "")]
	else:
		subtitle = what
	list_y = 300
	items = [{"text": "返回主菜单", "act": func(): Game.goto("menu")}]


func on_back() -> void:
	Game.goto("menu")
