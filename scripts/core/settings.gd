extends Node
## Persistent user settings: volumes, window scale, debug overlay, keyboard bindings.

const PATH := "user://settings.cfg"
## 原版按键：atk = X 攻击，jump = C 跳跃，special = Z 技能键，awk = Space 键（指令里的 Space），s1~s12 = 快捷栏。
const ACTIONS := ["left", "right", "up", "down", "atk", "jump", "special", "awk",
	"s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "s12", "start"]
const ACTION_NAMES := {
	"left": "左", "right": "右", "up": "上", "down": "下", "atk": "攻击 (X)", "jump": "跳跃 (C)", "special": "技能键 (Z)",
	"awk": "Space 键", "s1": "快捷栏 1", "s2": "快捷栏 2", "s3": "快捷栏 3", "s4": "快捷栏 4", "s5": "快捷栏 5",
	"s6": "快捷栏 6", "s7": "快捷栏 7", "s8": "快捷栏 8", "s9": "快捷栏 9", "s10": "快捷栏 10", "s11": "快捷栏 11",
	"s12": "快捷栏 12", "start": "暂停",
}
const PROFILES := ["solo", "left", "right"]
const PROFILE_NAMES := {"solo": "单人键盘", "left": "双人 P1（左侧）", "right": "双人 P2（右侧）"}

var master_vol := 0.8
var music_vol := 0.6
var sfx_vol := 0.8
var window_scale := 1.5
var fullscreen := false
var show_boxes := false
var rounds_to_win := 1        # 1 = 原版单局；2 = 3 局 2 胜
var binds: Dictionary = {}
var _applied_ms := -100000   # 上次由游戏自己切换窗口的时刻；系统全屏动画期间的中间状态不回写设置


func defaults() -> Dictionary:
	return {
		"solo": {
			"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
			"atk": [KEY_X], "jump": [KEY_C], "special": [KEY_Z],
			"s1": [KEY_A], "s2": [KEY_S], "s3": [KEY_D], "s4": [KEY_F], "s5": [KEY_G], "s6": [KEY_H],
			"awk": [KEY_SPACE], "start": [KEY_ESCAPE],
			"s7": [KEY_Q], "s8": [KEY_W], "s9": [KEY_E], "s10": [KEY_R], "s11": [KEY_T], "s12": [KEY_Y],
		},
		# P1 on the left half: WASD move, F/G/H buttons, R/T/Y + V/B/N skills
		"left": {
			"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S],
			"atk": [KEY_F], "jump": [KEY_G], "special": [KEY_H],
			"s1": [KEY_R], "s2": [KEY_T], "s3": [KEY_Y], "s4": [KEY_V], "s5": [KEY_B], "s6": [KEY_N],
			"awk": [KEY_SPACE], "start": [KEY_TAB],
		},
		# P2 on the right half: arrows (or IJKL) move; numpad or ; ' / buttons
		"right": {
			"left": [KEY_LEFT], "right": [KEY_RIGHT], "up": [KEY_UP], "down": [KEY_DOWN],
			"atk": [KEY_SEMICOLON, KEY_KP_1], "jump": [KEY_APOSTROPHE, KEY_KP_2], "special": [KEY_SLASH, KEY_KP_3],
			"s1": [KEY_P, KEY_KP_4], "s2": [KEY_BRACKETLEFT, KEY_KP_5], "s3": [KEY_BRACKETRIGHT, KEY_KP_6],
			"s4": [KEY_PERIOD, KEY_KP_7], "s5": [KEY_COMMA, KEY_KP_8], "s6": [KEY_BACKSLASH, KEY_KP_9],
			"awk": [KEY_ENTER, KEY_KP_0], "start": [KEY_BACKSPACE, KEY_KP_ENTER],
		},
	}


func _ready() -> void:
	binds = defaults()
	load_settings()
	apply()
	if DisplayServer.get_name() != "headless":
		get_tree().root.size_changed.connect(_on_window_resized, CONNECT_DEFERRED)


func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	master_vol = cf.get_value("audio", "master", master_vol)
	music_vol = cf.get_value("audio", "music", music_vol)
	sfx_vol = cf.get_value("audio", "sfx", sfx_vol)
	window_scale = cf.get_value("video", "scale", window_scale)
	fullscreen = cf.get_value("video", "fullscreen", fullscreen)
	show_boxes = cf.get_value("debug", "show_boxes", show_boxes)
	rounds_to_win = cf.get_value("match", "rounds_to_win", rounds_to_win)
	for p in PROFILES:
		var d: Dictionary = cf.get_value("binds", p, {})
		for a in d:
			if a in ACTIONS:
				binds[p][a] = d[a]


func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "master", master_vol)
	cf.set_value("audio", "music", music_vol)
	cf.set_value("audio", "sfx", sfx_vol)
	cf.set_value("video", "scale", window_scale)
	cf.set_value("video", "fullscreen", fullscreen)
	cf.set_value("debug", "show_boxes", show_boxes)
	cf.set_value("match", "rounds_to_win", rounds_to_win)
	for p in PROFILES:
		cf.set_value("binds", p, binds[p])
	cf.save(PATH)


func apply() -> void:
	apply_window()
	Sfx.apply_volumes()


## 只在启动和切换窗口倍数 / 全屏时调用：会把窗口移回屏幕中央。
func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_applied_ms = Time.get_ticks_msec()
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_RESIZE_DISABLED, false)   # 可自由拉伸：画面按 4:3 等比缩放、补黑边，不会变形
	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)   # 从全屏 / 平铺（“填充”）回到普通窗口，否则 window_set_size 不生效
	var screen := DisplayServer.screen_get_usable_rect()
	var size := Vector2i(int(800 * window_scale), int(600 * window_scale))
	if size.y > screen.size.y - 60:   # 留出标题栏
		size = Vector2i(int((screen.size.y - 60) * 4 / 3), screen.size.y - 60)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


## 用系统方式切换全屏（标题栏绿色按钮、Ctrl+Cmd+F）时，把“全屏”同步到设置并保存，设置界面显示一致、下次启动保持。
func _on_window_resized() -> void:
	if Time.get_ticks_msec() - _applied_ms < 1500:
		return
	var mode := DisplayServer.window_get_mode()
	var fs := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if fs != fullscreen:
		fullscreen = fs
		save_settings()


## 全局全屏快捷键 Ctrl+⌘+F（macOS 标准写法，任何界面、对战中都可用）：设为目标状态而不是“取反”，
## 即使系统菜单也响应了同一快捷键也不会来回切两次。键盘操作在按住 ⌘ 时被 Inputs 屏蔽，不会顺带放技能 / 确认。
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F \
			and event.ctrl_pressed and event.meta_pressed:
		fullscreen = DisplayServer.window_get_mode() not in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		save_settings()
		apply_window()
		get_viewport().set_input_as_handled()


## 窗口当前是否全屏（直接问 DisplayServer，不依赖设置里记录的值：绿色按钮 / Ctrl+⌘+F / 设置菜单进入都能判断对）。
func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return fullscreen
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]


## 标题画面 / 主菜单：全屏时按键盘 Esc 先退出全屏，返回 true（调用方本次不再做返回 / 进入等动作）。
## 只认物理 Esc 键；C / Backspace / 手柄 B 仍按原行为。
func esc_exits_fullscreen() -> bool:
	if not (is_fullscreen() and Input.is_physical_key_pressed(KEY_ESCAPE)):
		return false
	fullscreen = false
	save_settings()
	apply_window()
	return true


func key_name(code: int) -> String:
	return OS.get_keycode_string(code)
