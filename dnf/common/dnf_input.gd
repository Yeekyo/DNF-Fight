class_name DnfInput
extends RefCounted
## 输入状态 + 按键历史 + 原版搓招（skl [command]）匹配。
## 原版按键：X=普攻(ATTACK) C=跳跃(JUMP) Z=技能键(SKILL) Space=BUFF/觉醒键(BUFF)，另有技能快捷栏。
## skl [command] 记号：(UP)(DOWN)(LEFT)(RIGHT)(ATTACK)(JUMP)(SKILL)(BUFF)，"," 分隔先后，"&" 表示同时（按住）。
## 方向是相对朝向的：(RIGHT) = 前，(LEFT) = 后。

enum Key { UP, DOWN, LEFT, RIGHT, ATTACK, JUMP, SKILL, BUFF, BACK, FORWARD }

const TOKEN := {
	"(UP)": Key.UP, "(DOWN)": Key.DOWN, "(LEFT)": Key.BACK, "(RIGHT)": Key.FORWARD,
	"(ATTACK)": Key.ATTACK, "(JUMP)": Key.JUMP, "(SKILL)": Key.SKILL, "(BUFF)": Key.BUFF,
}
const BUTTONS := [Key.ATTACK, Key.JUMP, Key.SKILL, Key.BUFF]

var now_ms := 0.0
var held := {}               # Key -> true（绝对方向）
var history: Array = []      # [{key, t, used}]，绝对方向
var slot_queue: Array = []   # 快捷栏直接释放的技能 id


func set_key(k: int, down: bool) -> void:
	if down and not held.get(k, false):
		history.append({"key": k, "t": now_ms, "used": false})
	held[k] = down


func press(k: int) -> void:
	set_key(k, true)


func release(k: int) -> void:
	set_key(k, false)


## 一次性按下并松开（测试/AI 用）。
func tap(k: int) -> void:
	set_key(k, true)
	held[k] = false


func cast_slot(skill_id: int) -> void:
	slot_queue.append(skill_id)


func tick(dt_ms: float) -> void:
	now_ms += dt_ms
	while history.size() > 0 and now_ms - float(history[0]["t"]) > 1500.0:
		history.pop_front()


func is_held(k: int, facing := 1) -> bool:
	return held.get(_abs(k, facing), false)


## 在 within_ms 内按下且未被消耗（预输入缓冲）。
func pressed(k: int, within_ms := -1.0, facing := 1) -> bool:
	return _find_press(_abs(k, facing), DnfConst.INPUT_BUFFER_MS if within_ms < 0.0 else within_ms) >= 0


func consume(k: int, facing := 1) -> void:
	var i := _find_press(_abs(k, facing), DnfConst.INPUT_BUFFER_MS)
	if i >= 0:
		history[i]["used"] = true


func consume_all_buttons() -> void:
	for e in history:
		if e["key"] in BUTTONS:
			e["used"] = true


## 横向输入：-1/0/1（绝对方向）。
func axis_x() -> int:
	return int(held.get(Key.RIGHT, false)) - int(held.get(Key.LEFT, false))


func axis_y() -> int:
	return int(held.get(Key.DOWN, false)) - int(held.get(Key.UP, false))


## 双击方向进入跑动：最近两次同方向按下间隔 ≤ DOUBLE_TAP_MS，且第二次是刚刚。
func double_tapped(abs_dir: int) -> bool:
	var times := []
	for e in history:
		if e["key"] == abs_dir:
			times.append(float(e["t"]))
	if times.size() < 2:
		return false
	var a: float = times[-2]
	var b: float = times[-1]
	return b - a <= DnfConst.DOUBLE_TAP_MS and now_ms - b <= DnfConst.INPUT_BUFFER_MS


## 解析 skl [command] 记号为步骤列表：[[Key...], [Key...], ...]
static func parse_command(tokens: Array) -> Array:
	var steps: Array = []
	var cur: Array = []
	var joined := false
	for t in tokens:
		var s := str(t).strip_edges()
		if s == ",":
			if not cur.is_empty():
				steps.append(cur)
			cur = []
		elif s == "&":
			joined = true
		elif TOKEN.has(s):
			cur.append(TOKEN[s])
	if not cur.is_empty():
		steps.append(cur)
	return steps


## 匹配一条指令。成功时消耗末尾按键并返回 true。
## 末步：按钮须在缓冲时间内按下；同步里的方向（"&"）须处于按住状态。
## 前面各步：方向键按下记录须按顺序出现，相邻间隔 ≤ CMD_STEP_MS，总长 ≤ CMD_TOTAL_MS。
func match_command(steps: Array, facing: int) -> bool:
	if steps.is_empty():
		return false
	var last: Array = steps[-1]
	var button := -1
	for k in last:
		if k in BUTTONS:
			button = k
	if button < 0:
		return false
	var bi := _find_press(button, DnfConst.INPUT_BUFFER_MS)
	if bi < 0:
		return false
	for k in last:
		if k == button:
			continue
		if k in BUTTONS:
			if _find_press(k, DnfConst.INPUT_BUFFER_MS) < 0:
				return false
		elif not held.get(_abs(k, facing), false) and _find_press(_abs(k, facing), DnfConst.CMD_STEP_MS) < 0:
			return false
	var t_end: float = history[bi]["t"]
	var t_next := t_end
	var hi := bi - 1
	for si in range(steps.size() - 2, -1, -1):
		var want: int = _abs(steps[si][0], facing)
		var found := -1
		while hi >= 0:
			var e: Dictionary = history[hi]
			if t_next - float(e["t"]) > DnfConst.CMD_STEP_MS or t_end - float(e["t"]) > DnfConst.CMD_TOTAL_MS:
				break
			if e["key"] == want:
				found = hi
				break
			hi -= 1
		if found < 0:
			return false
		t_next = history[found]["t"]
		hi = found - 1
	history[bi]["used"] = true
	return true


func _abs(k: int, facing: int) -> int:
	if k == Key.FORWARD:
		return Key.RIGHT if facing >= 0 else Key.LEFT
	if k == Key.BACK:
		return Key.LEFT if facing >= 0 else Key.RIGHT
	return k


func _find_press(k: int, within_ms: float) -> int:
	for i in range(history.size() - 1, -1, -1):
		var e: Dictionary = history[i]
		if now_ms - float(e["t"]) > within_ms:
			return -1
		if e["key"] == k and not e["used"]:
			return i
	return -1
