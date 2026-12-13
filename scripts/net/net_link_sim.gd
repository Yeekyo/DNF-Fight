class_name NetLinkSim
extends RefCounted
## 可注入的网络模拟层（netplay_check 用）：发出去的包按 丢包率 / 基础延迟 + 抖动 / 断流时段 处理后再真正发出。
## 时间全部用调用方传入的 now_ms（虚拟时钟），测试不用真的等。

var loss := 0.0               # 0~1
var base_ms := 0.0            # 基础单程延迟
var jitter_ms := 0.0          # 额外随机延迟 0~jitter_ms
var outages: Array = []       # [[start_ms, end_ms], ...] 这些时段内全部丢弃
var rng := RandomNumberGenerator.new()
var sent := 0
var dropped := 0
var _queue: Array = []        # [{at, bytes}]


func _init(seed_value := 1) -> void:
	rng.seed = seed_value


func send(now_ms: float, bytes: PackedByteArray) -> void:
	sent += 1
	for o in outages:
		if now_ms >= float(o[0]) and now_ms < float(o[1]):
			dropped += 1
			return
	if loss > 0.0 and rng.randf() < loss:
		dropped += 1
		return
	_queue.append({"at": now_ms + base_ms + rng.randf() * jitter_ms, "bytes": bytes})


## 到期的包（可能乱序，和真实网络一样）。
func due(now_ms: float) -> Array:
	var out: Array = []
	var keep: Array = []
	for e in _queue:
		if float(e["at"]) <= now_ms:
			out.append(e["bytes"])
		else:
			keep.append(e)
	_queue = keep
	return out
