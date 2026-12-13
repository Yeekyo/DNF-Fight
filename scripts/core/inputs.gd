extends Node
## Reads keyboard profiles and gamepads into a uniform input state, plus edge-detected menu input.
## Sources: "kb_solo", "kb_left", "kb_right", "pad0", "pad1".

const BUTTONS := ["atk", "jump", "special", "awk", "s1", "s2", "s3", "s4", "s5", "s6", "s7", "s8", "s9", "s10", "s11", "s12", "start"]
const PAD_MAP := {
	"atk": JOY_BUTTON_X, "jump": JOY_BUTTON_A, "special": JOY_BUTTON_B, "s1": JOY_BUTTON_Y,
	"s2": JOY_BUTTON_LEFT_SHOULDER, "s3": JOY_BUTTON_RIGHT_SHOULDER, "s6": JOY_BUTTON_RIGHT_STICK,
	"awk": JOY_BUTTON_LEFT_STICK, "start": JOY_BUTTON_START,
}

var _menu_prev: Dictionary = {}
var _menu_now: Dictionary = {}
var _repeat: Dictionary = {}


func _process(_d: float) -> void:
	_menu_prev = _menu_now
	_menu_now = _menu_state()


func read(sources: Array) -> Dictionary:
	var x := 0
	var y := 0
	var held := {}
	for s in sources:
		var st := _read_one(s)
		if st["x"] != 0:
			x = st["x"]
		if st["y"] != 0:
			y = st["y"]
		for b in st["held"]:
			held[b] = true
	return {"x": x, "y": y, "held": held}


func _read_one(src: String) -> Dictionary:
	var held := {}
	var x := 0
	var y := 0
	if src.begins_with("kb_"):
		var prof: Dictionary = Settings.binds.get(src.substr(3), {})
		var cmd := Input.is_physical_key_pressed(KEY_META)   # 按住 ⌘ 时不读键盘（Ctrl+⌘+F 切全屏不顺带放技能；本作没有用到 ⌘ 的操作）
		var k := func(a: String) -> bool:
			if cmd:
				return false
			for code in prof.get(a, []):
				if Input.is_physical_key_pressed(int(code)):
					return true
			return false
		x = int(k.call("right")) - int(k.call("left"))
		y = int(k.call("down")) - int(k.call("up"))
		for b in BUTTONS:
			if k.call(b):
				held[b] = true
	elif src.begins_with("pad"):
		var pads := Input.get_connected_joypads()
		var i := int(src.substr(3))
		if i < pads.size():
			var dev: int = pads[i]
			var ax := Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
			var ay := Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
			x = (1 if ax > 0.5 else (-1 if ax < -0.5 else 0))
			y = (1 if ay > 0.5 else (-1 if ay < -0.5 else 0))
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT): x = -1
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT): x = 1
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP): y = -1
			if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN): y = 1
			for b in PAD_MAP:
				if Input.is_joy_button_pressed(dev, PAD_MAP[b]):
					held[b] = true
			if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > 0.5:
				held["s4"] = true
			if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > 0.5:
				held["s5"] = true
	return {"x": x, "y": y, "held": held}


# ---------------------------------------------------------------- menus (any device)
func _menu_state() -> Dictionary:
	var st := {}
	var keys := {
		"up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S], "left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D],
		"ok": [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_X, KEY_F, KEY_SEMICOLON],
		"back": [KEY_ESCAPE, KEY_BACKSPACE, KEY_C, KEY_G],
	}
	var cmd := Input.is_physical_key_pressed(KEY_META)   # 同上：⌘ 组合键不当作菜单确认 / 返回（F 也是菜单确认键）
	for a in keys:
		for code in keys[a]:
			if not cmd and Input.is_physical_key_pressed(code):
				st[a] = true
	for dev in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) < -0.5: st["up"] = true
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y) > 0.5: st["down"] = true
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) < -0.5: st["left"] = true
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT) or Input.get_joy_axis(dev, JOY_AXIS_LEFT_X) > 0.5: st["right"] = true
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_A) or Input.is_joy_button_pressed(dev, JOY_BUTTON_START): st["ok"] = true
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_B) or Input.is_joy_button_pressed(dev, JOY_BUTTON_BACK): st["back"] = true
	return st


## 把当前按住的键视为“已处理”：之后这些键不再产生菜单按下沿（例如 Esc 打开暂停时，不能再被当成“返回”）。
func flush_menu() -> void:
	_menu_now = _menu_state()
	_menu_prev = _menu_now


## True on the frame the menu action was pressed; directions auto-repeat while held.
func menu(action: String) -> bool:
	var now: bool = _menu_now.get(action, false)
	var before: bool = _menu_prev.get(action, false)
	if now and not before:
		_repeat[action] = Time.get_ticks_msec() + 350
		return true
	if now and action in ["up", "down", "left", "right"] and Time.get_ticks_msec() >= int(_repeat.get(action, 0)):
		_repeat[action] = Time.get_ticks_msec() + 90
		return true
	return false
