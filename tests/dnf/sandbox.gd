extends Node2D
## 交互沙盒：P1 键盘操作，P2 木桩。
## 方向键 移动（双击跑）  X 普攻  C 跳  Z 技能键  Space BUFF 键
## A S D F G H Q W E R T Y 快捷栏（按技能 ID 顺序放主动技能）
## Tab 切换职业  Backspace 复位  F2 显示/隐藏判定框  F3 木桩切换职业

const CLASSES := ["swordman_weaponmaster", "fighter_striker", "gunner_ranger", "mage_elementalist"]
const SLOT_KEYS := [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y]
const KEYMAP := {
	KEY_UP: DnfInput.Key.UP, KEY_DOWN: DnfInput.Key.DOWN, KEY_LEFT: DnfInput.Key.LEFT, KEY_RIGHT: DnfInput.Key.RIGHT,
	KEY_X: DnfInput.Key.ATTACK, KEY_C: DnfInput.Key.JUMP, KEY_Z: DnfInput.Key.SKILL, KEY_SPACE: DnfInput.Key.BUFF,
}

var world: DnfWorld
var wview: WorldView
var p1_class := 0
var p2_class := 0
var slots: Array = []
var hud: Label


func _ready() -> void:
	hud = Label.new()
	hud.position = Vector2(8, 360)
	hud.add_theme_font_size_override("font_size", 12)
	add_child(hud)
	_reset()


func _reset() -> void:
	if world:
		world.queue_free()
	world = DnfWorld.new()
	world.draw_debug = false
	add_child(world)
	move_child(world, 0)
	if wview:
		wview.queue_free()
	wview = WorldView.new(world)
	wview.show_boxes = true
	add_child(wview)
	move_child(wview, 1)
	world.add_character(CLASSES[p1_class], 0, Vector3(500, 90, 0), 1)
	world.add_character(CLASSES[p2_class], 1, Vector3(620, 90, 0), -1)
	var p1: DnfCharacter = world.chars[0]
	slots = []
	var ids := p1.skills.keys()
	ids.sort()
	for id in ids:
		var s: DnfSkill = p1.skills[id]
		if not s.is_passive() and s.get_script() != DnfSkill and slots.size() < SLOT_KEYS.size():
			slots.append(id)


func _unhandled_input(e: InputEvent) -> void:
	if not e is InputEventKey or e.echo:
		return
	var k: int = e.keycode
	var p1: DnfCharacter = world.chars[0]
	if KEYMAP.has(k):
		p1.inp.set_key(KEYMAP[k], e.pressed)
	elif e.pressed:
		var si := SLOT_KEYS.find(k)
		if si >= 0 and si < slots.size():
			p1.inp.cast_slot(slots[si])
		elif k == KEY_TAB:
			p1_class = (p1_class + 1) % CLASSES.size()
			_reset()
		elif k == KEY_F3:
			p2_class = (p2_class + 1) % CLASSES.size()
			_reset()
		elif k == KEY_BACKSPACE:
			_reset()
		elif k == KEY_F2:
			wview.show_boxes = not wview.show_boxes


func _process(_dt: float) -> void:
	if world == null or world.chars.is_empty():
		return
	var p1: DnfCharacter = world.chars[0]
	world.position = Vector2(400 - p1.pos.x, 200)
	var lines := ["%s  HP %d/%d  MP %d   [Tab 换职业 / F3 换木桩 / Backspace 复位]" % [p1.cdata.get("name"), p1.hp, p1.hp_max, p1.mp]]
	for i in slots.size():
		var s: DnfSkill = p1.skills[slots[i]]
		lines.append("%s %s %s %s" % [OS.get_keycode_string(SLOT_KEYS[i]), s.data.get("name", s.key),
			str(s.data.get("command_explain", "")).replace("操作指令", "").strip_edges(),
			"(CD %.1f)" % (s.cooldown_ms / 1000.0) if s.cooldown_ms > 0 else ""])
	hud.text = "\n".join(lines)
