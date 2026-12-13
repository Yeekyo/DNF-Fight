class_name StateHash
extends RefCounted
## 战斗世界的状态校验值（联机不同步检测 / determinism_check）。
## components()：按字段分组的校验值，不一致时能定位到“哪个角色的哪一类字段”；total()：合并成一个 u32。
## 浮点按原始位（var_to_bytes，double）参与，不做舍入：同一份程序、同样输入必须逐位一致。


static func _h(v: Variant) -> int:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(var_to_bytes(v))
	var d := ctx.finish()
	return d.decode_u32(0)


static func components(w) -> Dictionary:
	var out := {}
	out["world"] = _h([w.now_ms, w.rng.state, w.chars.size(), w.objects.size(), w.map_objs.size()])
	for i in w.chars.size():
		var c = w.chars[i]
		var tag := "c%d:%s" % [i, String(c.cid)]
		out[tag + ".pos"] = _h([c.pos, c.vel, c.facing])
		out[tag + ".hp"] = _h([c.hp, c.mp, c.hp_max, c.mp_max])
		out[tag + ".state"] = _h([c.state, c.hitstop_ms, c.cur_skill.key if c.cur_skill != null else ""])
		out[tag + ".ani"] = _h([c.ani.rel if c.ani != null else "", c.ani.index if c.ani != null else -1, c.ani.t_ms if c.ani != null else 0.0])
		var cds: Array = []
		var ids: Array = c.skills.keys()
		ids.sort()
		for id in ids:
			cds.append(c.skills[id].cooldown_ms)
		out[tag + ".cool"] = _h(cds)
		if c.status != null:
			var st: Array = []
			var ek: Array = c.status.effects.keys()
			ek.sort()
			for k in ek:
				st.append([k, c.status.effects[k].get("ms", 0.0)])
			var bk: Array = c.status.buffs.keys()
			bk.sort()
			for k in bk:
				st.append([k, c.status.buffs[k].get("ms", 0.0)])
			st.append(c.status.timers.size())
			out[tag + ".status"] = _h(st)
	var objs: Array = []
	for o in w.objects:
		objs.append([o.rel, o.pos, o.vel, o.t_ms, o.dead, o.hit_count.size()])
	out["objects"] = _h(objs)
	var mos: Array = []
	for m in w.map_objs:
		mos.append([m.pos, m.hp, m.dead])
	out["map_objs"] = _h(mos)
	return out


static func total(w) -> int:
	var c := components(w)
	var keys: Array = c.keys()
	keys.sort()
	var arr: Array = []
	for k in keys:
		arr.append(c[k])
	return _h(arr)


## 两份 components 的第一处不一致（按键名排序）；一致返回 ""。
static func first_diff(a: Dictionary, b: Dictionary) -> String:
	var keys: Array = a.keys()
	for k in b.keys():
		if not a.has(k):
			keys.append(k)
	keys.sort()
	for k in keys:
		if a.get(k, -1) != b.get(k, -1):
			return String(k)
	return ""
