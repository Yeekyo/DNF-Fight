class_name DnfAni
extends RefCounted
## 原版 .ani 播放器：按每帧 [DELAY]（毫秒）推进，提供当前帧的攻击框/受击框/[DAMAGE TYPE]/[SET FLAG]。
## 原版语义：
##   - 帧延迟单位 ms，攻速/移速/施放速度按比例缩短延迟（speed 倍率）；
##   - [LOOP] 1 时整段循环；有 [LOOP START] 时循环回到该帧；
##   - [DAMAGE TYPE] SUPERARMOR(1)/UNBREAKABLE(2) 自设置帧起一直生效，直到再次设置；
##   - [SET FLAG] n 是给程序的帧事件（技能代码在该帧做位移、生成投射物、判定分段等）。

var data: Dictionary
var rel: String
var frames: Array
var index := 0
var t_ms := 0.0
var speed := 1.0
var loop := false
var finished := false
var end_fired := false
var paused := false
var weapon := ""                # 武器类型（剑魂可选武器；空 = 默认武器的攻击框）
var _dt_per_frame: Array[int] = []
var _start_ms: Array[float] = []
var _total := 0.0
var _loop_start := 0


func _init(d: Dictionary, r := "") -> void:
	data = d
	rel = r
	frames = d.get("frames", [])
	loop = int(d.get("loop", 0)) != 0
	var dt := 0
	for i in frames.size():
		var f: Dictionary = frames[i]
		if f.has("dt"):
			dt = int(f["dt"])
		_dt_per_frame.append(dt)
		_start_ms.append(_total)
		_total += delay_of(i)
		if f.get("loop_start", false):
			_loop_start = i


func is_valid() -> bool:
	return not frames.is_empty()


func frame_count() -> int:
	return frames.size()


func delay_of(i: int) -> float:
	return maxf(1.0, float(frames[i].get("delay", 0)))


func frame() -> Dictionary:
	return frames[index] if index < frames.size() else {}


## 推进 dt 毫秒，返回本次进入的帧序号（不含当前已在的帧）。
func advance(dt_ms: float) -> Array[int]:
	var entered: Array[int] = []
	if finished or paused or frames.is_empty():
		return entered
	t_ms += dt_ms * speed
	while t_ms >= delay_of(index):
		t_ms -= delay_of(index)
		if index + 1 < frames.size():
			index += 1
			entered.append(index)
		elif loop:
			index = _loop_start
			entered.append(index)
		else:
			finished = true
			t_ms = 0.0
			break
	return entered


func set_frame(i: int) -> void:
	index = clampi(i, 0, max(0, frames.size() - 1))
	t_ms = 0.0
	finished = false
	end_fired = false


## 停在某帧（原版把长延迟帧当“保持帧”，由程序决定何时离开，例如跳跃上升/下落）。
func hold() -> void:
	t_ms = 0.0


func elapsed_ms() -> float:
	if frames.is_empty():
		return 0.0
	return (_total if finished else _start_ms[index] + t_ms)


func total_ms() -> float:
	return _total


func progress() -> float:
	return 1.0 if _total <= 0.0 else clampf(elapsed_ms() / _total, 0.0, 1.0)


func atk_boxes() -> Array:
	return _atk_of(frame())


## 帧的攻击框：剑魂换武器时用 atk_w[武器类型]（tools/build_reference.py 从该武器的武器图层动作合并），否则 atk（默认武器）。
func _atk_of(f: Dictionary) -> Array:
	if weapon != "" and f.has("atk_w"):
		return f["atk_w"].get(weapon, f.get("atk", []))
	return f.get("atk", [])


func dmg_boxes() -> Array:
	return frame().get("dmg", [])


func has_atk() -> bool:
	return not atk_boxes().is_empty()


## 本帧是否开启了一个新的攻击窗口（上一帧没有攻击框）。用于“同一段动画多次判定”。
func atk_window_started() -> bool:
	return has_atk() and (index == 0 or _atk_of(frames[index - 1]).is_empty())


func damage_type() -> int:
	return _dt_per_frame[index] if index < _dt_per_frame.size() else 0


func flag() -> int:
	return int(frame().get("flag", -1))


func frame_flag(i: int) -> int:
	return int(frames[i].get("flag", -1)) if i < frames.size() else -1


func sound() -> String:
	return str(frame().get("sound", ""))


## 第一个带 [SET FLAG] = f 的帧，找不到返回 -1。
func find_flag(f: int) -> int:
	for i in frames.size():
		if int(frames[i].get("flag", -1)) == f:
			return i
	return -1


## 第一个延迟 ≥ ms 的帧（原版用超长延迟表示“由程序控制的保持帧”）。
func find_hold_frame(from := 0, ms := 5000) -> int:
	for i in range(from, frames.size()):
		if int(frames[i].get("delay", 0)) >= ms:
			return i
	return -1


func first_atk_frame() -> int:
	for i in frames.size():
		if frames[i].has("atk"):
			return i
	return -1
