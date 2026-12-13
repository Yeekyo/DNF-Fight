extends Node
## Screen switching and match configuration shared between screens.

const SCREENS := {
	"title": "res://scripts/ui/title.gd",
	"menu": "res://scripts/ui/main_menu.gd",
	"select": "res://scripts/ui/select.gd",
	"stage": "res://scripts/ui/stage_select.gd",
	"versus": "res://scripts/ui/versus.gd",
	"battle": "res://scripts/battle/battle.gd",
	"result": "res://scripts/ui/result.gd",
	"settings": "res://scripts/ui/settings_menu.gd",
	"keybind": "res://scripts/ui/keybind.gd",
	"viewer": "res://scripts/ui/viewer.gd",
	"movelist": "res://scripts/ui/movelist.gd",
	"quickslot": "res://scripts/ui/quickslot.gd",
	"ladder": "res://scripts/ui/ladder.gd",
	"records": "res://scripts/ui/records.gd",
	"tower": "res://scripts/ui/tower.gd",
	"tower_battle": "res://scripts/battle/tower_battle.gd",
	"netplay": "res://scripts/ui/netplay.gd",
	"netplay_battle": "res://scripts/battle/netplay_battle.gd",
}

var root: Node
var current: Node
## mode: "pve" | "pvp" | "training" | "ladder"（闯关：同人机，对手由 Records.next_opponent 生成）| "tower"（死亡之塔，tower_start = 起始层）
##   | "netplay"（局域网联机：net_session / net_side / rounds / p1_slots / p2_slots，由联机房间填写）
var match_cfg: Dictionary = {
	"mode": "pve", "p1": "swordman_weaponmaster", "p2": "fighter_striker", "difficulty": "skilled", "stage": 0,
	"p1_level": 60, "p2_level": 60, "tower_start": 1,
}
var last_result: Dictionary = {}


func _ready() -> void:
	ThemeDB.fallback_font = Data.ui_font()
	ThemeDB.fallback_font_size = 18


func goto(name: String, params: Dictionary = {}) -> void:
	if current:
		current.queue_free()
		current = null
	var scr: GDScript = load(SCREENS[name])
	var node: Node = scr.new()
	if node.has_method("setup"):
		node.setup(params)
	current = node
	root.add_child(node)


## Input sources for each player given the mode.
func sources_for(player: int) -> Array:
	var mode: String = match_cfg["mode"]
	if mode == "pvp":
		return ["kb_left", "pad0"] if player == 0 else ["kb_right", "pad1"]
	return ["kb_solo", "pad0"] if player == 0 else []
