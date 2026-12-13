class_name NetCodec
extends RefCounted
## 联机 UDP 包的二进制编码（docs/联机设计.md §3）。小端，单包 < 128 字节。
##   公共头：type u8 · seq u32 · send_ts u32 · echo_ts u32 · echo_hold u16 · in_loss_permille u16
##   INPUT： ack_frame i32 · first_frame i32 · count u8 · count × input u16 · has_sum u8 [· sum_frame i32 · sum u32]
##   QUIT：  frame i32（认输时的帧；接收方据此判定对方认输）
##   PING：  无附加（等待开局 / 对局前测 RTT 用）

enum Type { INPUT = 1, QUIT = 2, PING = 3 }

const HEADER := 17


static func encode(p: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	var t: int = int(p.get("type", Type.INPUT))
	var n := 0
	match t:
		Type.INPUT:
			var inputs: Array = p.get("inputs", [])
			n = HEADER + 9 + inputs.size() * 2 + 1 + (8 if p.has("sum") else 0)
		Type.QUIT:
			n = HEADER + 4
		_:
			n = HEADER
	b.resize(n)
	b.encode_u8(0, t)
	b.encode_u32(1, int(p.get("seq", 0)) & 0xffffffff)
	b.encode_u32(5, int(p.get("send_ts", 0)) & 0xffffffff)
	b.encode_u32(9, int(p.get("echo_ts", 0)) & 0xffffffff)
	b.encode_u16(13, clampi(int(p.get("echo_hold", 0)), 0, 0xffff))
	b.encode_u16(15, clampi(int(p.get("in_loss", 0)), 0, 1000))
	var o := HEADER
	match t:
		Type.INPUT:
			var inputs: Array = p.get("inputs", [])
			b.encode_s32(o, int(p.get("ack", -1)))
			b.encode_s32(o + 4, int(p.get("first", 0)))
			b.encode_u8(o + 8, inputs.size())
			o += 9
			for v in inputs:
				b.encode_u16(o, int(v) & 0xffff)
				o += 2
			if p.has("sum"):
				b.encode_u8(o, 1)
				b.encode_s32(o + 1, int(p.get("sum_frame", 0)))
				b.encode_u32(o + 5, int(p["sum"]) & 0xffffffff)
			else:
				b.encode_u8(o, 0)
		Type.QUIT:
			b.encode_s32(o, int(p.get("frame", 0)))
	return b


## 解析失败返回空字典。
static func decode(b: PackedByteArray) -> Dictionary:
	if b.size() < HEADER:
		return {}
	var t := b.decode_u8(0)
	var p := {
		"type": t, "seq": b.decode_u32(1), "send_ts": b.decode_u32(5), "echo_ts": b.decode_u32(9),
		"echo_hold": b.decode_u16(13), "in_loss": b.decode_u16(15),
	}
	var o := HEADER
	match t:
		Type.INPUT:
			if b.size() < o + 9:
				return {}
			p["ack"] = b.decode_s32(o)
			p["first"] = b.decode_s32(o + 4)
			var cnt := b.decode_u8(o + 8)
			o += 9
			if b.size() < o + cnt * 2 + 1:
				return {}
			var inputs: Array = []
			for i in cnt:
				inputs.append(b.decode_u16(o))
				o += 2
			p["inputs"] = inputs
			if b.decode_u8(o) == 1:
				if b.size() < o + 9:
					return {}
				p["sum_frame"] = b.decode_s32(o + 1)
				p["sum"] = b.decode_u32(o + 5)
		Type.QUIT:
			if b.size() < o + 4:
				return {}
			p["frame"] = b.decode_s32(o)
		Type.PING:
			pass
		_:
			return {}
	return p
