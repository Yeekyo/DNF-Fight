class_name DnfWorld
extends Node2D
## 对战世界：固定 60Hz 推进角色与投射物、攻击框×受击框判定、伤害结算、命中停顿、决斗场连击修正。
## 也负责调试绘制（受击框蓝、攻击框红、影子、状态文字）。

var stage_rect := DnfConst.STAGE_RECT
var map: DnfMap = null      # 原版地图（可选）：可走网格、障碍物
var chars: Array = []
var objects: Array = []
## 生成后两帧内就消失的飞行物（近身开枪：子弹生成当帧就命中）不立刻释放，在消失处再显示 GHOST_MS，
## 否则画面一帧都画不到它（逻辑顺序：角色出招生成 → 判定命中销毁 → 渲染）。只影响显示，不参与判定。
const GHOST_MS := 34.0          # 估：约 2 帧
var ghosts: Array = []
var map_objs: Array = []    # 地图物件（DnfMapObject：陷阱 / 可破坏物件 / 妖精）
var trap_hit_ms := {}       # 目标 id → 上次被地刺打中的 now_ms（所有地刺共享冷却）
## 地图物件的画面事件（WorldView / battle 处理）：kind = spawn / hit / break / particle / fairy；obj = DnfMapObject；extra 见 dnf_map_object.gd
signal map_fx(kind, obj, extra)
var now_ms := 0.0
var paused := false
var draw_debug := true
signal hit_resolved(hit)  # 每次命中结算后（画面显示背击 / 破招 / 暴击 / 格挡用）
## 一次性画面特效（WorldView 播放，不影响逻辑）：原版由程序在某个点生成的特效 ani，例如枪口火光、子弹命中火花。
## path = pvf ani 路径；pos = 世界坐标锚点；opts：args = 替换图片路径里 %d%d 的字符串（如左轮火光 "04"）。
signal fx(path, pos, facing, opts)
## 震屏请求（原版 skl [shake screen] 强度 + 毫秒）：只影响画面，由对战场景处理，不进联机同步状态。
signal shake(level, ms)
## 全屏特效请求（屏幕坐标 800×600，只影响画面，由 WorldView 的 ScreenFx 播放，不进联机同步状态）：path = pvf ani；opts 见 scripts/render/screen_fx.gd。
signal screen_fx(path, at, opts)
var last_hitstop_ms := 0.0   # 最近一次 apply_hit 的实际打击停顿（_resolve_hits 给攻击方用）
var combo := {}           # 被打者 id -> {hits, dmg}
var log_hits := false
var hit_log: Array = []   # 最近命中记录（测试用）
var _rules := {}
var rng := RandomNumberGenerator.new()   # 几率判定（异常状态、暴击、MISS、异常抗性）；测试 / 录像可固定种子


## 使用原版地图：场地边界 = 可走区域外接矩形，障碍物挡路。
func set_map(m: DnfMap) -> void:
	map = m
	if m != null:
		stage_rect = m.walk_rect
		for e in m.dyn_objects:
			var o := DnfMapObject.new()
			o.setup(self, e["obj"], Vector3(e["x"], e["y"], e["z"]))
			add_map_object(o)


func add_map_object(o: DnfMapObject) -> void:
	map_objs.append(o)


## 移除一个角色（死亡之塔：倒下的 APC、换层时的敌人）：它的召唤体和物件一起消失。调用方负责清掉自己持有的引用（AI、HUD 目标）。
func remove_character(c) -> void:
	if not c in chars:
		return
	for s in chars:
		if s is DnfSummon and s.owner_char == c:
			s.removed = true
	for o in objects:
		if o.owner_char == c:
			o.kill()
	chars.erase(c)
	combo.erase(c.get_instance_id())
	trap_hit_ms.erase(c.get_instance_id())
	c.queue_free()


## 换地图（死亡之塔上楼）：清掉投射物、残留显示、地图物件、keep 以外的角色（含所有召唤体，不跨层保留，估），
## 重设场地边界与地图物件。保留的角色由调用方重新摆位置。
func change_map(m: DnfMap, keep: Array = []) -> void:
	for c in chars.duplicate():
		if c is DnfSummon or not c in keep:
			chars.erase(c)
			c.queue_free()
	for o in objects + ghosts:
		o.queue_free()
	objects.clear()
	ghosts.clear()
	map_objs.clear()
	combo.clear()
	trap_hit_ms.clear()
	hit_log.clear()
	stage_rect = DnfConst.STAGE_RECT
	set_map(m)


## 百分比几率判定。
func roll(pct: float) -> bool:
	return pct >= 100.0 or (pct > 0.0 and rng.randf() * 100.0 < pct)


func _ready() -> void:
	_rules = DnfData.pvp_rules()


## opts：level（默认 60）、stat_scale（默认 1.0）。
func add_character(cid: String, team: int, at: Vector3, face := 1, opts := {}) -> DnfCharacter:
	var c: DnfCharacter
	var path := "res://dnf/%s/%s.gd" % [cid, cid]
	if ResourceLoader.exists(path):
		c = load(path).new()
	else:
		c = DnfCharacter.new()
	c.pos = at
	c.facing = face
	c.level = int(opts.get("level", 60))
	c.stat_scale = float(opts.get("stat_scale", 1.0))
	c.weapon_type = String(opts.get("weapon", ""))
	add_child(c)
	chars.append(c)
	c.setup(cid, self, team)
	return c


## 召唤体 / 怪物（DnfSummon.spawn 调用）：和角色一样进 chars 参与判定与渲染；removed 后下一帧移除。
signal summon_added(s)


func add_summon(s, team_id: int, opts := {}) -> void:
	add_child(s)
	chars.append(s)
	s.setup_summon(self, team_id, opts)
	summon_added.emit(s)


## 某角色（召唤者）场上的召唤体，key 为空时返回全部。
func summons_of(owner_char, key := "") -> Array:
	return chars.filter(func(x): return x is DnfSummon and not x.removed and x.owner_char == owner_char \
		and (key == "" or x.mob_key == key))


func add_object(o: DnfPassiveObject) -> void:
	add_child(o)
	objects.append(o)
	# 自身没图、画面由原版 .ptl 粒子提供的物件（各种“爆炸”）：生成处播放粒子（生成器 spawn_ptl，WorldView._spawn_ptl）
	for p in o.data.get("spawn_ptl", []):
		if p is Dictionary:
			map_fx.emit("particle", o, {"ptl": p, "cid": o.cid})


func enemies_of(c) -> Array:
	if not c is DnfCharacter and not owner_valid(c):
		return []
	var team: int = c.team if c is DnfCharacter else c.owner_char.team
	return chars.filter(func(x): return x.team != team)


func _physics_process(_delta: float) -> void:
	if not paused:
		step(DnfConst.TICK_MS)
	if draw_debug:
		queue_redraw()


func step(dt: float) -> void:
	now_ms += dt
	for g in ghosts.duplicate():
		g.ghost_ms -= dt
		if g.ghost_ms <= 0.0:
			ghosts.erase(g)
			g.queue_free()
	for c in chars:
		c.step(dt)
	for c in chars.duplicate():   # 召唤体消失 / 死亡：它生成的物件（子弹、爆炸、领域）一起消失，避免判定引用已释放的召唤体
		if c is DnfSummon and c.removed:
			chars.erase(c)
			for o in objects:
				if o.owner_char == c:
					o.kill()
			c.queue_free()
	for o in objects:
		o.step(dt)
	for m in map_objs.duplicate():
		m.step(dt)
	_resolve_hits()
	_resolve_objects()
	_resolve_map_objects()
	_block_movement()
	map_objs = map_objs.filter(func(m): return not m.dead)
	for o in objects.duplicate():
		if o.dead:
			objects.erase(o)
			if o.t_ms < 2.5 * DnfConst.TICK_MS and not o.follow_owner and o.vel.length_squared() > 1.0:
				o.ghost_ms = GHOST_MS
				ghosts.append(o)
			else:
				o.queue_free()


# ------------------------------------------------------------------ 判定
func _resolve_hits() -> void:
	for a in chars:
		var boxes: Array = a.world_atk_boxes()
		if boxes.is_empty():
			continue
		for t in enemies_of(a):
			var tid: int = t.get_instance_id()
			if a.hit_targets.has(tid) or not _hittable(a, t, a.cur_atk):
				continue
			if DnfBox.any_overlap(boxes, t.world_dmg_boxes()):
				a.hit_targets[tid] = true
				var info: DnfAttackInfo = a.cur_atk
				if roll_miss(a, t, info):   # MISS：这一击对该目标作废（不扣血、不硬直、不停顿、不触发命中回调）
					continue
				var dmg := apply_hit(a, t, info)
				a.hitstop_ms = maxf(a.hitstop_ms, last_hitstop_ms)   # 本次命中实际的打击停顿（含武器修正）
				a.on_attack_hit(t, info, dmg)
	for o in objects:
		if not owner_valid(o):
			o.kill()
			continue
		var boxes: Array = o.world_atk_boxes()
		if boxes.is_empty():
			continue
		for t in enemies_of(o):
			if o.dead or not o.can_hit(t) or not _hittable(o.owner_char, t, o.info):
				continue
			if DnfBox.any_overlap(boxes, t.world_dmg_boxes()):
				if roll_miss(o.owner_char, t, o.info, o):
					# 投射物 MISS：记一次判定（按命中间隔再判，不会每帧重掷），不触发命中回调、不消失（穿过目标）
					var oid: int = t.get_instance_id()
					o.hit_count[oid] = int(o.hit_count.get(oid, 0)) + 1
					o.last_hit_ms[oid] = o.t_ms
					continue
				var dmg := apply_hit(o.owner_char, t, o.info, o)
				o.register_hit(t, dmg)
				if o.owner_char != null:
					o.owner_char.on_attack_hit(t, o.info, dmg, o)


# ------------------------------------------------------------------ 可受击 / 阻挡物件
## 物件的主人还在（主人为空 = 地图物件等无主物件，算有效；主人已释放 = 无效）。
func owner_valid(o) -> bool:
	return o.owner_char == null or is_instance_valid(o.owner_char)


func _enemy_team(a, b) -> bool:
	if not (a is DnfCharacter or owner_valid(a)) or not (b is DnfCharacter or owner_valid(b)):
		return false
	var ta: int = a.team if a is DnfCharacter else (a.owner_char.team if a.owner_char != null else -1)
	var tb: int = b.team if b is DnfCharacter else (b.owner_char.team if b.owner_char != null else -2)
	return ta != tb


## 角色攻击框 / 投射物 打到敌方的可受击物件；敌方投射物撞上挡弹物件时消失。
func _resolve_objects() -> void:
	var walls: Array = objects.filter(func(o): return not o.dead and (o.hittable or o.blocks_projectiles))
	if walls.is_empty():
		return
	for a in chars:
		var boxes: Array = a.world_atk_boxes()
		if boxes.is_empty():
			continue
		for w in walls:
			var wid: int = w.get_instance_id()
			if w.hittable and _enemy_team(a, w) and not a.hit_targets.has(wid) and DnfBox.any_overlap(boxes, w.world_body_boxes()):
				a.hit_targets[wid] = true
				w.take_object_damage(raw_damage(a, a.cur_atk))
	for p in objects:
		if p.dead or p.hittable or p.blocks_projectiles:
			continue
		var pb: Array = p.world_atk_boxes()
		if pb.is_empty():
			continue
		for w in walls:
			if w.dead or not _enemy_team(p, w) or not DnfBox.any_overlap(pb, w.world_body_boxes()):
				continue
			var wid: int = w.get_instance_id()
			if w.hittable and p.can_hit(w):
				w.take_object_damage(raw_damage(p.owner_char, p.info))
				p.hit_count[wid] = int(p.hit_count.get(wid, 0)) + 1
				p.last_hit_ms[wid] = p.t_ms
			if w.blocks_projectiles:
				p.kill()
				break


## 角色攻击框 / 投射物 打到地图上的可破坏物件（一次攻击对同一物件只算一下；投射物按它的命中间隔）。
func _resolve_map_objects() -> void:
	var targets: Array = map_objs.filter(func(m): return m.hittable and not m.broken and not m.dead)
	if targets.is_empty():
		return
	for a in chars:
		var boxes: Array = a.world_atk_boxes()
		if boxes.is_empty():
			continue
		for m in targets:
			var mid: int = m.get_instance_id()
			if not a.hit_targets.has(mid) and DnfBox.any_overlap(boxes, m.body_boxes()):
				a.hit_targets[mid] = true
				m.take_damage(raw_damage(a, a.cur_atk))
	for p in objects:
		if p.dead or p.hittable or p.owner_char == null or not owner_valid(p):
			continue
		var pb: Array = p.world_atk_boxes()
		if pb.is_empty():
			continue
		for m in targets:
			if p.can_hit(m) and DnfBox.any_overlap(pb, m.body_boxes()):
				m.take_damage(raw_damage(p.owner_char, p.info))
				p.hit_count[m.get_instance_id()] = int(p.hit_count.get(m.get_instance_id(), 0)) + 1
				p.last_hit_ms[m.get_instance_id()] = p.t_ms


## 物件受到的伤害（没有防御）：攻击力 × % + 固定值。
func raw_damage(att, info: DnfAttackInfo) -> int:
	if info == null:
		return 0
	if att == null:
		return int(info.power_fixed)
	var mag := info.attack_type == "magic"
	var atk: float = att.stat("magical attack" if mag else "physical attack")
	return maxi(1, int(atk * info.power_pct / 100.0 + fixed_part(atk, info.power_fixed)))


## 固定伤害部分随攻击力放大（DnfConst.FIXED_ATK_DIV，估）；没有攻击者（地图陷阱）时按原值，在调用处处理。
static func fixed_part(atk: float, fixed: float) -> float:
	return fixed * atk / DnfConst.FIXED_ATK_DIV


## 挡路的物件（冰墙）：敌方角色在地面附近时不能穿过，按横向推到较近的一侧。地图障碍物对所有角色生效。
func _block_movement() -> void:
	if map != null:
		for c in chars:
			if c.pos.z <= 80.0 and c.state != DnfCharacter.State.GRABBED:
				for bb in map.obstacles:
					_push_out(c, bb)
				for m in map_objs:
					if m.blocks():
						_push_out(c, m.block_box())
	for w in objects:
		if w.dead or not w.blocks_movement:
			continue
		for c in chars:
			if not _enemy_team(c, w) or c.pos.z > 80.0 or c.state == DnfCharacter.State.GRABBED:
				continue
			for b in w.world_body_boxes():
				_push_out(c, b)


func _push_out(c: DnfCharacter, bb: AABB) -> void:
	var half := float(c.chr_base("width", [40, 10])[0]) / 2.0
	if c.pos.y < bb.position.y or c.pos.y > bb.end.y:
		return
	if c.pos.x + half <= bb.position.x or c.pos.x - half >= bb.end.x:
		return
	# 从穿入最浅的一侧推出（纵向走进障碍时只退回纵向，不能横向一下弹出半个障碍宽度——会像闪现）；
	# 推出点在场地外或不可走时换下一侧
	var cands := [
		Vector2(bb.position.x - half, c.pos.y), Vector2(bb.end.x + half, c.pos.y),
		Vector2(c.pos.x, bb.position.y - 0.01), Vector2(c.pos.x, bb.end.y + 0.01),
	]
	cands.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return a.distance_squared_to(Vector2(c.pos.x, c.pos.y)) < b.distance_squared_to(Vector2(c.pos.x, c.pos.y)))
	for q: Vector2 in cands:
		if stage_rect.has_point(q) and (map == null or map.walkable(q.x, q.y)):
			c.pos.x = q.x
			c.pos.y = q.y
			return
	var cx := bb.position.x + bb.size.x / 2.0
	c.pos.x = bb.position.x - half if c.pos.x < cx else bb.end.x + half


## 目标当前能否被这条攻击信息命中（无敌、被别人抓住、倒地 / 浮空限制）。
func can_hit(att, t: DnfCharacter, info: DnfAttackInfo) -> bool:
	return _hittable(att, t, info)


func _hittable(att, t: DnfCharacter, info: DnfAttackInfo) -> bool:
	if info == null or t.is_invincible():
		return false
	if t.state == DnfCharacter.State.GRABBED and t.grabbed_by != att:
		return false
	if t.state in [DnfCharacter.State.DOWN, DnfCharacter.State.GETUP] and not info.can_hit_down:
		return false
	if t.is_airborne() and not info.can_hit_air:
		return false
	return true


# ------------------------------------------------------------------ 命中 / 回避（MISS）
## MISS 几率（%，估）= clamp((目标回避 − 攻击方命中 + 攻击 [stuck]) × DnfConst.STUCK_RATE, 0, 100)。
##   - 命中 / 回避见 DnfCharacter.hit_rate / evasion_rate（武器 [stuck] / [stuck resistance]、技能 mods、失明）；
##     公平决斗场基础命中 = 基础回避 = 0，所以同武器对打时只剩武器 [stuck]（太刀 / 魔杖 / 战镰 +1 → 0.5%，其余 0）。
##   - 不参与（必中）：抓取（is_grab；原版抓取 atk 也都是 [stuck] −1000）、无攻击者（地图陷阱 / 妖精）、info.extra.no_miss、
##     攻击 [stuck] ≤ −100（必中类）。异常状态的持续伤害不走 apply_hit，不会 MISS。
## 只在“碰撞判定”处掷（_resolve_hits 的角色攻击框 / 投射物、DnfCharacter.area_hit）；技能脚本手动 apply_hit（抓取落地、
## 已确认命中后的追加段、召唤物 hit_target）不再判 MISS。
func miss_chance(att, t, info: DnfAttackInfo) -> float:
	if att == null or not is_instance_valid(att) or info == null or info.is_grab or info.extra.get("no_miss", false):
		return 0.0
	if not att.has_method("hit_rate") or not t.has_method("evasion_rate"):
		return 0.0
	var pct: float = (t.evasion_rate() - att.hit_rate() + info.stuck) * DnfConst.STUCK_RATE
	return clampf(pct, 0.0, 100.0)


## 掷 MISS（确定性：world.rng；几率为 0 时不消耗随机数）。MISS 时发出 hit_resolved（hit.miss = true，画面显示 MISS）。
func roll_miss(att, t, info: DnfAttackInfo, from_object = null) -> bool:
	var pct := miss_chance(att, t, info)
	if pct <= 0.0 or not roll(pct):
		return false
	var src = from_object if from_object != null else att
	hit_resolved.emit({"attacker": att, "target": t, "info": info, "object": from_object, "source": src,
		"back": false, "counter": false, "crit": false, "blocked": false, "miss": true, "dmg": 0})
	if log_hits:
		hit_log.append({"t": now_ms, "src": info.source, "att": att.cid, "dmg": 0, "state": t.state_name(), "miss": true})
	return true


## 结算一次命中，返回伤害。抓取落地、技能脚本手动结算也走这里（不判 MISS，见 roll_miss）。
## from_object：投射物 / 召唤物命中时传入（背击、格挡按它的位置判方向）。
## 震屏：level = 原版 skl [shake screen] 第 1 个值（1~5），ms = 持续毫秒。
func request_shake(level: float, ms: float) -> void:
	shake.emit(level, ms)


## 在屏幕坐标播放一次全屏特效（暗天波动眼结束时的红眼 / 玻璃碎裂等原版程序生成的屏幕特效）。
func play_screen_fx(path: String, at: Vector2, opts := {}) -> void:
	screen_fx.emit(path, at, opts)


func play_fx(path: String, at: Vector3, face: int, opts := {}) -> void:
	if path != "":
		fx.emit(path, at, face, opts)


func apply_hit(att, t: DnfCharacter, info: DnfAttackInfo, from_object = null) -> int:
	# 攻击者 / 目标已释放（召唤体到时消失后，技能脚本的延时回调仍可能结算）：不结算
	if (att != null and not is_instance_valid(att)) or not is_instance_valid(t) or info == null:
		return 0
	last_hitstop_ms = info.hitstop_ms
	var src = from_object if from_object != null else att
	var hit := {"attacker": att, "target": t, "info": info, "object": from_object, "source": src,
		"back": false, "counter": false, "crit": false, "blocked": false, "dmg": 0}
	if src != null and not info.is_grab:
		var side := signf(src.pos.x - t.pos.x)
		hit["back"] = side != 0.0 and int(side) == -t.facing
	hit["counter"] = att != null and is_counter_state(t)
	var dmg := compute_damage(att, t, info)
	var crit_pct := DnfConst.CRIT_RATE + (DnfConst.BACK_CRIT_BONUS if hit["back"] else 0.0) \
		+ float(info.extra.get("crit_bonus", 0.0)) + (float(att.mods.get("crit_pct", 0.0)) if att != null else 0.0)
	if att != null and info.reaction != "none" and roll(crit_pct):
		hit["crit"] = true
		dmg = int(dmg * DnfConst.CRIT_MULT)
	if hit["counter"]:
		dmg = int(dmg * DnfConst.COUNTER_DMG_MULT)
	hit["dmg"] = dmg
	t.pre_take_hit(hit)
	if hit["blocked"]:
		hit["dmg"] = 0
		hit_resolved.emit(hit)
		return 0
	info = _with_weapon_hit(att, hit["info"])
	hit["info"] = info
	last_hitstop_ms = info.hitstop_ms
	dmg = int(hit["dmg"])
	var tid := t.get_instance_id()
	if att != null:   # 地图陷阱（无攻击者）不计入连击，也不吃连击修正
		var c: Dictionary = combo.get(tid, {"hits": 0, "dmg": 0})
		c["hits"] += 1
		c["dmg"] += dmg
		combo[tid] = c
	t.take_hit(att, info, dmg)
	if hit["counter"] and t.state == DnfCharacter.State.HIT:
		t.hitstun_ms *= DnfConst.COUNTER_STUN_MULT
	hit_resolved.emit(hit)
	if log_hits:
		hit_log.append({"t": now_ms, "src": info.source, "att": att.cid if att else "", "dmg": dmg, "state": t.state_name()})
	return dmg


## 武器命中修正（DnfCharacter.weapon_hit）：打击停顿、命中类型 / 出血（extra.hit_fx，受击特效用）。
## 有修正时复制一份攻击信息，不改共用的 atk 数据；不用随机数（联机确定性）。
func _with_weapon_hit(att, info: DnfAttackInfo) -> DnfAttackInfo:
	if not att is DnfCharacter or not is_instance_valid(att):
		return info
	var wh: Dictionary = att.weapon_hit(info)
	if String(wh["type"]) == "" and float(wh["hitstop_ms"]) < 0.0:
		return info
	var c := info.copy()
	if float(wh["hitstop_ms"]) >= 0.0:
		c.hitstop_ms = float(wh["hitstop_ms"])
	if String(wh["type"]) != "":
		c.extra["hit_fx"] = {"type": wh["type"], "blood": wh["blood"], "impact": wh["impact"]}
	return c


## 破招：被打的一方正在出招（普攻、跑攻、跳攻、技能动作中）。
func is_counter_state(t: DnfCharacter) -> bool:
	return t.state in [DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK,
		DnfCharacter.State.JUMP_ATTACK, DnfCharacter.State.SKILL]


## 伤害 = 攻击力 × 技能% + 固定值，× (1 - 防御减伤) × 属性 × 决斗场连击修正 × 被动增伤
func compute_damage(att, t: DnfCharacter, info: DnfAttackInfo) -> int:
	if att == null:
		return int(info.power_fixed)
	var mag := info.attack_type == "magic"
	var atk: float = att.stat("magical attack" if mag else "physical attack")
	# 攻击力加成 %（含力量 / 智力点数换算，DnfCharacter.atk_pct）
	atk *= 1.0 + (att.atk_pct(mag) if att.has_method("atk_pct") else float(att.mods.get("mag_atk_pct" if mag else "phys_atk_pct", 0.0))) / 100.0
	var wr: Array = att.weapon_skill_rates(info) if att is DnfCharacter else [1.0, 1.0]   # 武器技能系数（chr [weapon skill info]）
	var raw := atk * info.power_pct / 100.0 * float(wr[0]) + fixed_part(atk, info.power_fixed) * float(wr[1])
	var def := t.stat("magical defense" if mag else "physical defense")
	var red := def / (def + DnfConst.DEF_K * float(att.level))
	var elem := 1.0
	if info.element in ["fire", "water", "light", "dark"]:
		elem = 1.0 - t.stat("%s resistance" % info.element) / 10.0 * 0.0045  # 估：DNF 属性抗性 1 点 ≈ 0.45%
	var dmg := raw * (1.0 - red) * elem * combo_factor(t) * (1.0 + float(att.mods.get("damage_pct", 0.0)) / 100.0) * DnfConst.DAMAGE_SCALE
	if t.status.has("stun"):   # 对眩晕目标增伤（剑魂钝器精通）
		dmg *= 1.0 + float(att.mods.get("vs_stun_pct", 0.0)) / 100.0
	return maxi(1, int(dmg))


## 决斗场连击伤害修正（etc/pvprevisiontable/combodamagerevisiontable.etc）。
## 表为 [阈值, 减免%] 成对：推测阈值是“本次连击已造成伤害占目标最大 HP 的百分比”。
func combo_factor(t: DnfCharacter) -> float:
	var table: Array = _rules.get("pvp combo damage reduce", [])
	var c: Dictionary = combo.get(t.get_instance_id(), {"dmg": 0})
	var ratio := float(c["dmg"]) / maxf(1.0, t.hp_max) * 100.0
	var reduce := 0.0
	for i in range(0, table.size() - 1, 2):
		if ratio >= float(table[i]):
			reduce = float(table[i + 1])
	return 1.0 - reduce / 100.0


func on_recovered(c) -> void:
	combo.erase(c.get_instance_id())


# ------------------------------------------------------------------ 调试绘制
func _draw() -> void:
	if not draw_debug:
		return
	draw_rect(Rect2(stage_rect.position.x, stage_rect.position.y, stage_rect.size.x, stage_rect.size.y), Color(1, 1, 1, 0.06))
	var ent: Array = chars + objects
	ent.sort_custom(func(a, b): return a.pos.y < b.pos.y)
	for e in ent:
		draw_circle(Vector2(e.pos.x, e.pos.y), 4.0, Color(0, 0, 0, 0.5))
		if e is DnfCharacter:
			for b in e.world_dmg_boxes():
				draw_rect(DnfBox.screen_rect(b), Color(0.3, 0.6, 1, 0.9), false, 1.0)
		for b in e.world_atk_boxes():
			draw_rect(DnfBox.screen_rect(b), Color(1, 0.2, 0.2, 0.9), false, 2.0)
		if e is DnfCharacter:
			var top := Vector2(e.pos.x - 40, e.pos.y - e.pos.z - 130)
			var txt := "%s %s" % [e.cdata.get("name", e.cid), e.state_name()]
			if e.cur_skill != null:
				txt += " [%s]" % e.cur_skill.data.get("name", e.cur_skill.key)
			draw_string(ThemeDB.fallback_font, top, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
			draw_rect(Rect2(top + Vector2(0, 4), Vector2(80, 4)), Color(0.2, 0.2, 0.2))
			draw_rect(Rect2(top + Vector2(0, 4), Vector2(80 * e.hp / e.hp_max, 4)), Color(0.9, 0.2, 0.2))
