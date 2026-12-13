class_name LockstepInput
extends RefCounted
## 延迟锁步的输入缓冲（docs/联机设计.md §2~§4）。只管“帧号 → 按键”，不碰网络和战斗。
##   - 本地第 f 帧采到的按键记到 f + delay 帧（输入延迟）；前 delay 帧双方都是空按键。
##   - inputs_for(f)：双方第 f 帧按键都齐了返回 {"ok": true, "local", "remote"}，否则 {"ok": false}（需等待）。
##   - 发送包带最近 redundancy 帧，并补齐对方 ack 之后尚未确认的帧（最多 redundancy_max），丢包不需要重传。
## 按键是 u16 位掩码，具体位的含义由接入对战时定义（NetInputBits）。

var delay := 2
var redundancy := 8
var redundancy_max := 16

var _local := {}        # frame -> int
var _remote := {}       # frame -> int
var local_head := -1    # 已写入的最大本地帧
var remote_head := -1   # 连续收齐的最大对方帧（之前全部都有）
var remote_ack := -1    # 对方确认收齐的最大本地帧
var _remote_max := -1   # 收到过的最大对方帧（可能不连续）


func _init(delay_frames := 2, redundancy_frames := 8, redundancy_cap := 16) -> void:
	delay = delay_frames
	redundancy = redundancy_frames
	redundancy_max = redundancy_cap
	for f in delay:
		_local[f] = 0
		_remote[f] = 0
	local_head = delay - 1
	remote_head = delay - 1


## 写入本地第 sim_frame 帧采到的按键（生效于 sim_frame + delay）。按帧顺序调用；同一帧重复调用只记第一次。
func add_local(sim_frame: int, bits: int) -> void:
	var f := sim_frame + delay
	if f <= local_head:
		return
	for k in range(local_head + 1, f):   # 理论上不会跳帧，保险起见补空
		_local[k] = 0
	_local[f] = bits & 0xffff
	local_head = f


## 收到对方 INPUT 包。
func receive(first: int, inputs: Array, ack: int) -> void:
	for i in inputs.size():
		var f := first + i
		if not _remote.has(f):
			_remote[f] = int(inputs[i])
			_remote_max = maxi(_remote_max, f)
	while _remote.has(remote_head + 1):
		remote_head += 1
	remote_ack = maxi(remote_ack, ack)


func has_frame(f: int) -> bool:
	return _local.has(f) and _remote.has(f)


func inputs_for(f: int) -> Dictionary:
	if not has_frame(f):
		return {"ok": false}
	return {"ok": true, "local": _local[f], "remote": _remote[f]}


## 本次要发出的帧区间：[first, local_head]，覆盖最近 redundancy 帧和对方未确认的帧（上限 redundancy_max）。
func outgoing() -> Dictionary:
	if local_head < 0:
		return {"first": 0, "inputs": []}
	var first := mini(local_head - redundancy + 1, remote_ack + 1)
	first = maxi(first, local_head - redundancy_max + 1)
	first = maxi(first, 0)
	var arr: Array = []
	for f in range(first, local_head + 1):
		arr.append(int(_local.get(f, 0)))
	return {"first": first, "inputs": arr}


## 已消费的旧帧可以丢掉（保留最近 120 帧便于排查）。
func forget_before(f: int) -> void:
	var cut := f - 120
	for k in _local.keys():
		if k < cut:
			_local.erase(k)
	for k in _remote.keys():
		if k < cut:
			_remote.erase(k)


## 本地相对对方领先的帧数估计：本地已采样到的帧 − 对方已发来的帧（再扣掉单程延迟的帧数）。
func lead_frames(one_way_frames: float) -> float:
	return float(local_head) - (float(_remote_max) + one_way_frames)
