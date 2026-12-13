class_name DnfSummon
extends DnfCharacter
## 召唤体 / 怪物实体（开发文档“召唤体系”）。继承 DnfCharacter：物理、受击 / 浮空 / 倒地、异常状态、命中结算、渲染全部复用，
## 只把“输入 + 技能”换成一个按配置驱动的大脑（_think）。数据是 tools/build_reference.py mobs 生成的“伪职业”
## DNF-Fight/dnf/common/mob/<名>/data/（cid = "common/mob/<名>"；character.json 的 motions / attack_info / mob）。
##
## 用法（召唤技能）：
##   var s := DnfSummon.spawn(world, "magefirespirit", owner, Vector3(...), {
##       "life_ms": 20000, "hp_ratio": 0.3, "level": 51,
##       "attacks": [{"id": "melee", "motion": "attack", "idx": 0, "atk": 0, "pct": 77, "fixed": 19,
##                    "cd_ms": 1668, "range_x": 80, "range_y": 20, "kind": "melee"}],
##       "brain": "follow"})
## 怪物（死亡之塔二期）：owner = null，opts.team 指定阵营，hp / 攻防取 opts（或按 .mob 等级换算），brain = "chase"。
##
## attacks 条目：
##   motion / idx   播放的动作（character.json motions 里的列表名与下标，如 "attack" 0、"etc" 2）
##   atk            攻击信息：int = mob attack_info 下标，String = atk rel，"" = 不带攻击信息（远程 / 自定义）
##   pct / fixed    攻击力 %（召唤者 / 自身攻击力）与固定伤害（走 DnfWorld 的固定伤害通道 fixed_part）
##   cd_ms          冷却；range_x / range_y 触发距离（横向 / 纵深）
##   kind           "melee"：动作自带攻击框；"ranged"：hit_frame 帧（或 hit_ms 毫秒）对射程内目标直接结算，播 hit_fx；
##                  "self"：不需要目标（buff / 自爆等，只调 on_use）
##   hits / hit_gap_ms 远程多段；magic（bool）强制魔法攻击；element；status {kind, pct, ms}；reaction（"down" / "launch"…）
##   on_use         Callable(summon, entry, target)：出招时回调（技能脚本做特殊效果，如生成投射物）
## brain："follow"（跟随主人、索敌）/ "follow_only"（只跟随不出手）/ "chase"（只追敌，怪物）/ "turret"（不移动）/ "hover"（浮空跟随，floating height）

const DEATH_REMOVE_MS := 700.0      # 估：死亡倒地后多久移除
const THINK_MS := 100.0             # 大脑决策间隔（估，避免每帧抖动）
const FOLLOW_LEASH := 220.0         # 估：离主人超过这个距离就往回走
const FOLLOW_SIDE := 90.0           # 估：跟随时站在主人身后这么远

var owner_char: DnfCharacter = null
var mob_key := ""
var mob := {}                        # character.json 的 mob 字段
var life_ms := -1.0                  # < 0 = 永久
var removed := false                 # DnfWorld 下一帧移除
var attacks: Array = []
var cds := {}
var brain := "follow"
var sight := 450.0
var target = null
var think_left := 0.0
var death_ms := -1.0
var floating := 0.0
var pending: Array = []              # 远程攻击的延迟结算 [{t, e, target, left_hits}]
var tags := {}                       # 技能脚本自用（如“狂化”“标靶”）
var extra := {}
var on_expire: Callable              # 消失（时间到 / 被打死）时回调：Callable(summon, killed: bool)
var cur_entry := {}                  # 当前出招的 attacks 条目（近战命中时结算其异常状态）
var stat_bonus := {}                 # 运行时加成（召唤兽狂化、跟随等）：move_pct / atk_speed_pct / cd_pct / str / int
# ---- 怪物模式（死亡之塔，spawn_monster 生成；召唤体不启用，行为与之前一致）
var monster_mode := false
var modules := {}                    # .mob 引擎模块（MobBuilder 解析）：throw / counter / hold / dash / warp / ready
var atk_gap_ms := 1500.0             # [attack delay]：两次出招的最短间隔
var gap_left := 0.0
var warlike := 100.0                 # [warlike]：射程内时出手几率%（每次决策）
var cur_idx := -1                    # 当前出招的 [attack motion] 下标（模块按它匹配）
var act := {}                        # 进行中的模块动作 {type, phase, t, …}
var behavior = null                  # DnfMobBehavior（DNF-Fight/dnf/common/mobs/<mob_key>.gd，可选）
var alpha := 1.0                     # 画面透明度（瞬移时 0；AniView 读取）
var _throws: Array = []              # 本次出招待在 throw frame 生成的 [throw attack]


## 生成一个召唤体（或怪物）并加入世界。owner 可为 null（怪物，用 opts.team）。
static func spawn(w, key: String, owner: DnfCharacter, at: Vector3, opts := {}) -> DnfSummon:
	var s := DnfSummon.new()
	s.mob_key = key
	s.owner_char = owner
	s.pos = at
	s.facing = owner.facing if owner != null else int(opts.get("facing", 1))
	s.level = int(opts.get("level", owner.level if owner != null else 60))
	w.add_summon(s, owner.team if owner != null else int(opts.get("team", 1)), opts)
	return s


func setup_summon(w, team_id: int, opts: Dictionary) -> void:
	setup("common/mob/" + mob_key, w, team_id)
	mob = cdata.get("mob", {})
	attacks = opts.get("attacks", [])
	brain = String(opts.get("brain", "follow" if owner_char != null else "chase"))
	life_ms = float(opts.get("life_ms", -1.0))
	var ms = mob.get("sight", 450)
	sight = float(opts.get("sight", float(ms[0] if ms is Array else ms)))
	if sight <= 0.0:
		sight = 450.0   # 估：原版视野为 0 的（Ez-8 等）由程序直接指定目标
	floating = float(opts.get("floating", float(mob.get("floating_height", 0)) if brain == "hover" else 0.0))
	if floating > 0.0:
		gravity_scale = 0.0
		pos.z = floating
	_init_stats(opts)
	if opts.has("tags"):
		tags = opts["tags"].duplicate()
	monster_mode = bool(opts.get("monster", false))
	if monster_mode:
		_setup_monster(opts)
	to_state(State.STAY)


## 属性：防御按召唤者面板 × .mob 防御%，攻击力 = 召唤者攻击力 × SUMMON_ATK_RATIO（估）× .mob 攻击力%（技能数值写在 attacks 的 pct / fixed 里），
## HP = 召唤者 HP 上限 × hp_ratio（估；原版召唤兽 HP 由怪物等级表 × [ability category] HP MAX% 决定，exe 内公式未知）。
## 速度类取 .mob 原值（与职业的 fairpvpstat 同单位）。怪物（无召唤者）用 opts.stats 或默认值。
func _init_stats(opts: Dictionary) -> void:
	var ab: Dictionary = mob.get("ability", {})
	var base: Dictionary = owner_char.stats.duplicate() if owner_char != null else opts.get("stats", {}).duplicate()
	for k in ["move speed", "attack speed", "cast speed", "hit recovery", "weight", "jump power"]:
		var v = mob.get(k.replace(" ", "_"))
		if v is Array and not v.is_empty():
			base[k] = float(v[0])
		elif v != null:
			base[k] = float(v)
	if owner_char != null:
		base["physical defense"] = owner_char.stat("physical defense") * float(ab.get("EQUIPMENT_PHYSICAL_DEFENSE", 100)) / 100.0
		base["magical defense"] = owner_char.stat("magical defense") * float(ab.get("EQUIPMENT_MAGICAL_DEFENSE", 100)) / 100.0
		# 攻击力：原版召唤物用自己按等级成长的属性（技能 % 乘的是召唤物自己的攻击力，远低于玩家），这里取
		# 召唤者攻击力 × SUMMON_ATK_RATIO（估）× .mob [ability category] 攻击力%；opts.atk_ratio 可单独覆盖。
		var ar := float(opts.get("atk_ratio", DnfConst.SUMMON_ATK_RATIO))
		base["physical attack"] = owner_char.stat("physical attack") * ar * float(ab.get("EQUIPMENT_PHYSICAL_ATTACK", 100)) / 100.0
		base["magical attack"] = owner_char.stat("magical attack") * ar * float(ab.get("EQUIPMENT_MAGICAL_ATTACK", 100)) / 100.0
	stats = base
	stat_scale = 1.0
	if opts.has("hp"):
		hp_max = float(opts["hp"])
	elif owner_char != null:
		hp_max = owner_char.hp_max * float(opts.get("hp_ratio", 0.3)) * float(ab.get("HP MAX", 100)) / 100.0
	else:
		hp_max = float(base.get("HP MAX", 20000.0))
	hp = hp_max
	mp_max = 1.0
	mp = 1.0


func rate(kind: String) -> float:
	var r := super.rate(kind)
	match kind:
		"move":
			r *= 1.0 + float(stat_bonus.get("move_pct", 0.0)) / 100.0
		"attack":
			r *= 1.0 + float(stat_bonus.get("atk_speed_pct", 0.0)) / 100.0
	if monster_mode and kind == "move":   # 怪物按 .mob [move speed] 相对职业基准换算（同 fairpvpstat 单位，剑魂 850）
		r *= float(stats.get("move speed", 850.0)) / maxf(1.0, float(monster_cfg()["move_speed_ref"]))
	return r


# ================================================================== 每逻辑帧
func step(dt: float) -> void:
	if removed:
		return
	if life_ms >= 0.0 and hp > 0.0:
		life_ms -= dt
		if life_ms <= 0.0:
			expire(false)
			return
	if hp <= 0.0:
		if death_ms < 0.0:
			death_ms = 0.0
			if on_expire.is_valid():
				on_expire.call(self, true)
		death_ms += dt
		if death_ms >= DEATH_REMOVE_MS:
			removed = true
	for k in cds.keys():
		cds[k] = float(cds[k]) - dt * (1.0 + float(stat_bonus.get("cd_pct", 0.0)) / 100.0)
	_tick_pending(dt)
	super.step(dt)
	if monster_mode and not removed:
		gap_left -= dt
		_step_act(dt)
		if behavior != null:
			behavior.step(self, dt)
	if floating > 0.0 and hp > 0.0 and state in [State.STAY, State.MOVE, State.ATTACK]:
		pos.z = floating
		vel.z = 0.0
		position = Vector2(pos.x, pos.y - pos.z)


## 立即消失（时间到 / 被技能回收）。killed = false 时不播倒地。
func expire(killed := false) -> void:
	if removed:
		return
	if on_expire.is_valid() and death_ms < 0.0:
		on_expire.call(self, killed)
	removed = true


func _update_state(dt: float) -> void:
	if state in [State.STAY, State.MOVE] and hp > 0.0:
		think_left -= dt
		if think_left <= 0.0:
			think_left = THINK_MS
			_think()
		return
	if state == State.ATTACK:
		return   # 动作播完由 _on_ani_end 回到待机
	super._update_state(dt)


func _on_ani_end() -> void:
	if monster_mode and (_act_ani_end() or (behavior != null and behavior.on_ani_end(self))):
		return
	if state == State.ATTACK:
		to_state(State.STAY)
		if monster_mode:
			gap_left = atk_gap_ms
		return
	super._on_ani_end()


func _on_frame(i: int) -> void:
	super._on_frame(i)
	if not monster_mode:
		return
	if state == State.ATTACK:
		for m in _throws.duplicate():
			if i == int(_mv(m, "throw_frame", 0)):
				_do_throw(m)
				_throws.erase(m)
	if behavior != null:
		behavior.on_frame(self, i)


func to_state(st: int) -> void:
	if st == State.MOVE and motion("move") == "":
		state = st   # 没有移动动作的（炮台、自爆机器人）：保持待机动作滑动
		state_ms = 0.0
		return
	super.to_state(st)


## 没有受击 / 倒地动作的召唤体（炮台等）：受击不切动作，只扣血。
func take_hit(attacker, info: DnfAttackInfo, dmg: int) -> void:
	if motion("damage_1") == "" and motion("down") == "":
		hp = maxf(0.0, hp - dmg)
		damaged.emit(attacker, info, dmg)
		if hp <= 0.0:
			to_state(State.DEAD)
		return
	var was_holding: bool = monster_mode and act.get("type", "") == "hold" and act.get("phase", "") == "hold"
	if was_holding:   # 抓取中被打：放开目标
		_end_hold(false)
	super.take_hit(attacker, info, dmg)
	if monster_mode and hp > 0.0:
		if act.get("type", "") in ["dash", "jump", "warp"] and state in [State.HIT, State.AIR, State.DOWN]:
			act = {}
			alpha = 1.0
		_try_counter(attacker)
		if behavior != null:
			behavior.on_hit_taken(self, attacker, info, dmg)


# ================================================================== 大脑
func _think() -> void:
	if monster_mode:
		_think_monster()
		return
	if brain == "follow_only":   # 召唤兽跟随：只跟随召唤者，不索敌
		target = null
		_follow_owner()
		return
	target = _pick_target()
	if target != null:
		for e in attacks:
			if _cd_ok(e) and _in_range(e, target):
				use_attack(e, target)
				return
		if brain != "turret":
			_approach(target)
			return
	elif brain != "turret":
		for e in attacks:   # 不需要目标的招（buff 等）
			if String(e.get("kind", "")) == "self" and _cd_ok(e):
				use_attack(e, null)
				return
		if owner_char != null and brain in ["follow", "hover"]:
			_follow_owner()
			return
	_idle()


func _pick_target():
	var best = null
	var bd := INF
	var focus = tags.get("focus_target")   # 魔力印记等：优先打标记目标
	if focus != null and is_instance_valid(focus) and focus.hp > 0.0 and absf(focus.pos.x - pos.x) <= sight * 1.5:
		return focus
	for e in world.enemies_of(self):
		if not is_instance_valid(e) or e.hp <= 0.0 or (e is DnfSummon and e.removed):
			continue
		var d := absf(e.pos.x - pos.x) + absf(e.pos.y - pos.y) * 2.0
		if absf(e.pos.x - pos.x) <= sight and d < bd:
			bd = d
			best = e
	return best


func _cd_ok(e: Dictionary) -> bool:
	return float(cds.get(String(e.get("id", e.get("motion", "")) + str(e.get("idx", 0))), 0.0)) <= 0.0


func _in_range(e: Dictionary, t) -> bool:
	if String(e.get("kind", "")) == "self":
		return true
	return absf(t.pos.x - pos.x) <= float(e.get("range_x", 100)) and absf(t.pos.y - pos.y) <= float(e.get("range_y", 30)) * 1.5


func _approach(t) -> void:
	var want := 0.0   # 停在最远那招射程的 0.7 处；没有攻击配置时 60
	for e in attacks:
		if String(e.get("kind", "")) != "self":
			want = maxf(want, float(e.get("range_x", 80)) * 0.7)
	if want <= 0.0:
		want = 60.0
	var dx: float = t.pos.x - pos.x
	var dy: float = t.pos.y - pos.y
	var mx := 0.0
	if absf(dx) > want:
		mx = signf(dx)
	var my := 0.0 if absf(dy) <= 8.0 else signf(dy)
	facing = int(signf(dx)) if dx != 0.0 else facing
	_move(mx, my)


func _follow_owner() -> void:
	var o: DnfCharacter = owner_char
	if o == null or not is_instance_valid(o):
		_idle()
		return
	var spot := Vector2(o.pos.x - o.facing * FOLLOW_SIDE, o.pos.y)
	var dx := spot.x - pos.x
	var dy := spot.y - pos.y
	if absf(dx) < 30.0 and absf(dy) < 12.0:
		facing = o.facing
		_idle()
		return
	if absf(o.pos.x - pos.x) > FOLLOW_LEASH or absf(dx) >= 30.0 or absf(dy) >= 12.0:
		_move(signf(dx) if absf(dx) >= 30.0 else 0.0, signf(dy) if absf(dy) >= 12.0 else 0.0)


func _move(mx: float, my: float) -> void:
	if mx == 0.0 and my == 0.0:
		_idle()
		return
	if mx != 0.0:
		facing = int(mx)
	vel.x = mx * DnfConst.WALK_X * rate("move")
	vel.y = my * DnfConst.WALK_Y * rate("move")
	if state != State.MOVE:
		to_state(State.MOVE)


func _idle() -> void:
	vel.x = 0.0
	vel.y = 0.0
	if state != State.STAY:
		to_state(State.STAY)


## 出招（技能脚本也可直接调用）。
func use_attack(e: Dictionary, t) -> void:
	if monster_mode and behavior != null and behavior.on_attack(self, e, t):
		return
	cds[String(e.get("id", e.get("motion", "")) + str(e.get("idx", 0)))] = float(e.get("cd_ms", 2000))
	cur_entry = e
	if t != null and t.pos.x != pos.x:
		facing = int(signf(t.pos.x - pos.x))
	vel.x = 0.0
	vel.y = 0.0
	state = State.ATTACK
	state_ms = 0.0
	if monster_mode:
		_prepare_modules(e, t)   # 先登记 throw（throw frame 可能是第 0 帧，play_ani 里就会触发）
	var m := motion(String(e.get("motion", "attack")), int(e.get("idx", 0)))
	if m == "":
		m = motion("waiting")
	play_ani(m, "attack")
	ani.loop = false   # 用循环动作（待机等）代替攻击动作时也要能结束
	cur_atk = null
	var atk = e.get("atk", "")
	if String(e.get("kind", "melee")) == "melee":
		var rel := ""
		if atk is int or atk is float:
			var lst: Array = mob.get("attack_info", [])
			rel = String(lst[int(atk)]) if int(atk) < lst.size() and lst[int(atk)] != null else ""
		elif String(atk) != "":
			rel = String(atk)
		cur_atk = set_attack(rel) if rel != "" else _make_info(e)
		_apply_entry(cur_atk, e)
		if not _ani_has_atk():   # 动作没有攻击框：退化成“出手帧直接结算”
			_queue_ranged(e, t)
	elif String(e.get("kind", "")) == "ranged":
		_queue_ranged(e, t)
	var cb = e.get("on_use")
	if cb is Callable and cb.is_valid():
		cb.call(self, e, t)
	if monster_mode:
		_start_modules(e, t)


func _ani_has_atk() -> bool:
	if ani == null:
		return false
	for f in ani.frames:
		if not (f.get("atk", []) as Array).is_empty():
			return true
	return false


func _frame_start(i: int) -> float:
	var t := 0.0
	for k in mini(i, ani.frame_count()):
		t += ani.delay_of(k)
	return t


func _make_info(e: Dictionary) -> DnfAttackInfo:
	var info := DnfAttackInfo.new()
	info.attack_type = "magic" if bool(e.get("magic", false)) else "physic"
	return info


func _apply_entry(info: DnfAttackInfo, e: Dictionary) -> void:
	if info == null:
		return
	info.source = "summon:" + mob_key
	info.power_pct = float(e.get("pct", 100.0)) * (1.0 + float(tags.get("atk_bonus_pct", 0.0)) / 100.0)
	info.power_fixed = float(e.get("fixed", 0.0)) * (1.0 + float(tags.get("atk_bonus_pct", 0.0)) / 100.0)
	if e.has("magic"):
		info.attack_type = "magic" if bool(e["magic"]) else "physic"
	if e.has("element"):
		info.element = String(e["element"])
	if e.has("reaction"):
		info.reaction = String(e["reaction"])
	if e.has("lift"):
		info.lift_up = float(e["lift"])
	if e.has("push"):
		info.push_aside = float(e["push"])


func _queue_ranged(e: Dictionary, t) -> void:
	if t == null or int(e.get("hits", 1)) <= 0:   # hits = 0：伤害由技能回调生成的物件给
		return
	var at := float(e.get("hit_ms", -1.0))
	if at < 0.0:
		var fi := int(e.get("hit_frame", -1))
		at = _frame_start(fi) / maxf(0.01, ani.speed) if fi >= 0 else ani.total_ms() * 0.5 / maxf(0.01, ani.speed)
	pending.append({"t": at, "e": e, "target": t, "left": int(e.get("hits", 1))})


func _tick_pending(dt: float) -> void:
	for p in pending.duplicate():
		p["t"] -= dt
		if p["t"] > 0.0:
			continue
		var t = p["target"]
		var e: Dictionary = p["e"]
		if t != null and is_instance_valid(t) and hp > 0.0 and t.hp > 0.0 \
				and absf(t.pos.x - pos.x) <= float(e.get("range_x", 300)) * 1.2:
			hit_target(t, e)
		p["left"] -= 1
		if p["left"] > 0:
			p["t"] = float(e.get("hit_gap_ms", 150))
		else:
			pending.erase(p)


## 对目标直接结算一次（远程攻击、爆炸、技能脚本用）。
func hit_target(t, e: Dictionary) -> int:
	var info := _make_info(e)
	_apply_entry(info, e)
	if e.has("hitstun_ms"):
		info.force_hit_stun_ms = float(e["hitstun_ms"])
	var dmg: int = world.apply_hit(self, t, info)
	var fx = e.get("hit_fx")
	if fx is String and fx != "":
		world.play_fx(fx, Vector3(t.pos.x, t.pos.y, t.pos.z + 60.0), facing)
	var st = e.get("status")
	if st is Dictionary and dmg > 0 and world.roll(float(st.get("pct", 100))):
		t.apply_status(String(st["kind"]), float(st.get("ms", 2000)), st.get("params", {}), self)
	return dmg


## 范围内所有敌人各结算一次（爆炸、光环）。
func hit_area(radius_x: float, radius_y: float, e: Dictionary, center := Vector3.INF) -> int:
	var c := pos if center == Vector3.INF else center
	var n := 0
	for t in world.enemies_of(self):
		if is_instance_valid(t) and t.hp > 0.0 and absf(t.pos.x - c.x) <= radius_x and absf(t.pos.y - c.y) <= radius_y:
			hit_target(t, e)
			n += 1
	return n


## tags.dmg_taken_pct：受到的伤害按百分比（屏障 / 格挡等，怪物行为脚本设置）。
func pre_take_hit(hit: Dictionary) -> void:
	super.pre_take_hit(hit)
	if tags.has("dmg_taken_pct"):
		hit["dmg"] = int(float(hit["dmg"]) * float(tags["dmg_taken_pct"]) / 100.0)


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	var st = cur_entry.get("status")
	if from_object == null and st is Dictionary and dmg > 0 and world.roll(float(st.get("pct", 100))):
		target.apply_status(String(st["kind"]), float(st.get("ms", 2000)), st.get("params", {}), self)
	if owner_char != null and is_instance_valid(owner_char):
		owner_char.hit_landed.emit(target, info, dmg)   # 伤害记在召唤者名下（统计 / 技能联动）


# ================================================================== 怪物（死亡之塔二期，开发文档“召唤体系 · 怪物”）
## 怪物 = 不设主人的 DnfSummon（brain "chase"，team 1）。攻击表由 .mob [attack kind] 自动生成（auto_attacks），
## 原版引擎内置模块（[throw attack] / [counter attack] / [hold attack] / [dash attack] / [warp attack] / [ready action] /
## [jumpattack motion]）在这里通用实现；个别怪物的特殊招式写在 DNF-Fight/dnf/common/mobs/<mob_key>.gd（DnfMobBehavior）。
## 数值（HP / 攻防 / 楼层系数 / 各种估值）在 data/config/tower.json 的 monster 段。
const MOB_INDEX := "res://dnf/common/mob/index.json"
const BEHAVIOR_DIR := "res://dnf/common/mobs/"
const MONSTER_DEFAULTS := {
	"level": 50, "ref_hp": 12000.0, "ref_attack": 1500.0, "ref_defense": 2500.0, "floor_scale_per_floor": 0.01,
	"move_speed_ref": 850.0, "range_default": 80.0, "range_y_default": 30.0, "warlike_wait_ms": 400.0,
	"dash_speed_scale": 1.5, "hold_unit_ms": 100.0, "hold_tick_ms": 400.0, "hold_tick_pct": 35.0,
	"counter_approach_px": 160.0, "jump_vx_max": 420.0, "first_attack_delay_ms": 600.0}
static var _index := {}
static var _mcfg := {}


static func monster_cfg() -> Dictionary:
	if _mcfg.is_empty():
		var d = DnfData.load_json("res://data/config/tower.json")
		var m = d.get("monster", {}) if d is Dictionary else {}
		_mcfg = MONSTER_DEFAULTS.duplicate()
		if m is Dictionary:
			for k in m:
				if not String(k).begins_with("_"):
					_mcfg[k] = m[k]
	return _mcfg


## .mob 编号（monster.lst）或目录名 → 目录名（common/mob/<名>）。
static func mob_key_of(id_or_key) -> String:
	if id_or_key is String and not String(id_or_key).is_valid_int():
		return String(id_or_key)
	if _index.is_empty():
		var d = DnfData.load_json(MOB_INDEX)
		_index = d if d is Dictionary else {}
	return String(_index.get("mobs", {}).get(str(int(id_or_key)), ""))


## 死亡之塔怪物编号表（index.json "tower"）。
static func tower_mob_ids() -> Array:
	mob_key_of(0)
	return _index.get("tower", [])


## 生成一只怪物。opts：floor（楼层，属性 × (1 + (层 − 1) × floor_scale_per_floor)）、scale（额外倍率）、team（默认 1）、
## facing、hp / stats（覆盖）、brain（默认 chase）。属性 = ref_* × .mob [ability category] 倍率 × 楼层系数（全部估值）。
static func spawn_monster(w, id_or_key, at: Vector3, opts := {}) -> DnfSummon:
	var key := mob_key_of(id_or_key)
	if key == "" or not FileAccess.file_exists(DnfData.class_file("common/mob/" + key, "character.json")):
		push_error("spawn_monster：没有怪物数据 %s（先 build_assets.py --only mobs + build_reference.py mobs）" % str(id_or_key))
		return null
	var cfg := monster_cfg()
	var ab: Dictionary = DnfData.character("common/mob/" + key).get("mob", {}).get("ability", {})
	var k := (1.0 + (float(opts.get("floor", 1)) - 1.0) * float(cfg["floor_scale_per_floor"])) * float(opts.get("scale", 1.0))
	var o: Dictionary = opts.duplicate()
	o["monster"] = true
	o["team"] = int(opts.get("team", 1))
	o["brain"] = String(opts.get("brain", "chase"))
	o["level"] = int(cfg["level"])
	if not o.has("hp"):
		o["hp"] = float(cfg["ref_hp"]) * float(ab.get("HP MAX", 100)) / 100.0 * k
	var st: Dictionary = opts.get("stats", {}).duplicate()
	var pairs := {"physical attack": "EQUIPMENT_PHYSICAL_ATTACK", "magical attack": "EQUIPMENT_MAGICAL_ATTACK",
		"physical defense": "EQUIPMENT_PHYSICAL_DEFENSE", "magical defense": "EQUIPMENT_MAGICAL_DEFENSE"}
	for s in pairs:
		if not st.has(s):
			var ref := float(cfg["ref_attack"] if s.ends_with("attack") else cfg["ref_defense"])
			st[s] = ref * float(ab.get(pairs[s], 100)) / 100.0 * (k if s.ends_with("attack") else 1.0)
	st["HP MAX"] = o["hp"]
	o["stats"] = st
	return spawn(w, key, null, at, o)


func _setup_monster(opts: Dictionary) -> void:
	var cfg := monster_cfg()
	modules = mob.get("modules", {})
	var d = mob.get("attack_delay", 1500)
	atk_gap_ms = float(d[0] if d is Array else d)
	var wl = mob.get("warlike", 100)
	warlike = float(wl[0] if wl is Array else wl)
	gap_left = float(opts.get("first_attack_delay_ms", cfg["first_attack_delay_ms"]))
	if attacks.is_empty():
		attacks = auto_attacks()
	for m in modules.get("warp", []):   # 瞬移招的冷却
		for e in attacks:
			if int(e.get("idx", -1)) == int(_mv(m, "attack_index", -1)):
				e["cd_ms"] = float(_mv(m, "cool_time", 10000))
	var path := BEHAVIOR_DIR + mob_key + ".gd"
	if ResourceLoader.exists(path):
		var scr = load(path)
		if scr is GDScript and (scr as GDScript).can_instantiate():
			behavior = scr.new()
			behavior.setup(self)
		else:
			push_error("怪物行为脚本无法实例化：%s" % path)


## [attack kind]（每招 12 个数，估）：[0] 选用权重、[3] 是否由 AI 主动使用、[4] 横向射程上限、[5] 横向下限、
## [8] / [10] 纵深射程。射程 0 = 用该动作攻击框的实际伸展距离。use = 0 的招只给模块 / 行为脚本调用（auto = false）。
func auto_attacks() -> Array:
	var cfg := monster_cfg()
	var out: Array = []
	var kinds: Array = mob.get("attack_kind", [])
	var infos: Array = mob.get("attack_info", [])
	for i in kinds.size():
		var k: Array = kinds[i]
		if k.size() < 12 or motion("attack", i) == "":
			continue
		var w := float(k[0])
		var rx := float(k[4])
		var ry := maxf(float(k[8]), float(k[10]))
		var reach := _motion_reach(motion("attack", i))
		if rx <= 0.0:
			rx = reach.x if reach.x > 0.0 else float(cfg["range_default"])
		if ry <= 0.0:
			ry = reach.y if reach.y > 0.0 else float(cfg["range_y_default"])
		out.append({"id": "a%d" % i, "motion": "attack", "idx": i,
			"atk": i if i < infos.size() and infos[i] != null else "",
			"kind": "melee", "weight": w, "auto": int(k[3]) == 1 and w > 0.0,
			"range_x": rx, "range_min": float(k[5]), "range_y": ry, "cd_ms": 0.0, "pct": 100.0, "fixed": 0.0})
	return out


## 动作所有攻击框的最远伸展（x = 前方，y = 纵深半宽），用于射程写 0 的招。
func _motion_reach(rel: String) -> Vector2:
	var d := DnfData.ani(cid, rel)
	var r := Vector2.ZERO
	for f in d.get("frames", []):
		for b in f.get("atk", []):
			if b is Array and b.size() >= 6:
				r.x = maxf(r.x, float(b[0]) + float(b[3]))
				r.y = maxf(r.y, absf(float(b[1])) + float(b[4]) * 0.5)
	return r


func attack_entry(idx: int) -> Dictionary:
	for e in attacks:
		if int(e.get("idx", -1)) == idx and String(e.get("motion", "attack")) == "attack":
			return e
	return {}


static func _mv(m: Dictionary, k: String, default = 0):
	var v = m.get(k)
	if v is Array:
		return v[0] if not v.is_empty() else default
	return default if v == null else v


func _mods(kind: String) -> Array:
	return modules.get(kind, [])


# ---------------------------------------------------------------- 决策
func _think_monster() -> void:
	if behavior != null and behavior.think(self):
		return
	target = _pick_target()
	if target == null:
		_idle()
		return
	var dx: float = target.pos.x - pos.x
	if gap_left <= 0.0:
		var cands: Array = []
		var wsum := 0.0
		for e in attacks:
			if bool(e.get("auto", false)) and _cd_ok(e) and _in_band(e, target):
				cands.append(e)
				wsum += float(e.get("weight", 1.0))
		if not cands.is_empty():
			if not world.roll(warlike):
				gap_left = float(monster_cfg()["warlike_wait_ms"])
				_face(dx)
				_idle()
				return
			var r: float = world.rng.randf() * wsum
			for e in cands:
				r -= float(e.get("weight", 1.0))
				if r <= 0.0:
					use_attack(e, target)
					return
			use_attack(cands[-1], target)
			return
	_approach_band(target)


func _in_band(e: Dictionary, t) -> bool:
	var ax := absf(t.pos.x - pos.x)
	return ax <= float(e.get("range_x", 80)) and ax >= float(e.get("range_min", 0)) \
		and absf(t.pos.y - pos.y) <= float(e.get("range_y", 30))


## 走到权重最高的可用招的射程带内（横向 [下限, 上限]、纵深对齐）；冷却中停在射程带边缘等待。
func _approach_band(t) -> void:
	var best := {}
	for e in attacks:
		if bool(e.get("auto", false)) and (best.is_empty() or float(e.get("weight", 0)) > float(best.get("weight", 0))):
			best = e
	var dx: float = t.pos.x - pos.x
	var dy: float = t.pos.y - pos.y
	var lo := float(best.get("range_min", 0.0))
	var hi := float(best.get("range_x", 80.0))
	var want := clampf((lo + hi) * 0.5, lo + 5.0, maxf(lo + 5.0, hi * 0.8)) if not best.is_empty() else 60.0
	var mx := 0.0
	if absf(dx) > want + 10.0:
		mx = signf(dx)
	elif absf(dx) < lo:
		mx = -signf(dx) if dx != 0.0 else -float(facing)
	var ry := float(best.get("range_y", 30.0)) * 0.7
	var my := signf(dy) if absf(dy) > maxf(6.0, ry) else 0.0
	if mx == 0.0 and my == 0.0:
		_face(dx)
		_idle()
		return
	_move(mx, my)
	if mx < 0.0 and dx > 0.0 or mx > 0.0 and dx < 0.0:
		_face(dx)   # 后退时仍面向目标


func _face(dx: float) -> void:
	if dx != 0.0:
		facing = int(signf(dx))


# ---------------------------------------------------------------- 模块：出招前 / 出招后
func _prepare_modules(e: Dictionary, _t) -> void:
	act = {}
	_throws.clear()
	cur_idx = int(e.get("idx", -1)) if String(e.get("motion", "attack")) == "attack" else -1
	if cur_idx < 0:
		return
	for m in _mods("throw"):
		if int(_mv(m, "attack_index", -1)) == cur_idx:
			_throws.append(m)
	for m in _mods("ready"):   # [ready action]：该招开始时播放蓄力特效
		if int(_mv(m, "motion_index", -1)) == cur_idx:
			for p in m.get("effect_ani", []):
				world.play_fx(String(p), pos, facing)


func _start_modules(e: Dictionary, t) -> void:
	if cur_idx < 0:
		return
	for m in _mods("throw"):   # 投掷招的伤害只来自投射物（动作没有攻击框时不走“出手帧直接结算”）
		if int(_mv(m, "attack_index", -1)) == cur_idx:
			pending.clear()
			break
	for m in _mods("hold"):
		if int(_mv(m, "attack_index", -1)) == cur_idx:
			act = {"type": "hold", "phase": "try", "t": 0.0, "m": m}
			pending.clear()
			return
	for m in _mods("dash"):
		if int(_mv(m, "attack_index", -1)) == cur_idx:
			_start_dash(m, e)
			return
	for m in _mods("warp"):
		if int(_mv(m, "attack_index", -1)) == cur_idx:
			act = {"type": "warp", "phase": "cast", "t": 0.0, "m": m, "target": t}
			pending.clear()
			return
	var ja := motion("jumpattack")
	if ja != "" and motion("attack", cur_idx) == ja:
		_start_jump(e, t)


func _step_act(dt: float) -> void:
	if act.is_empty():
		return
	act["t"] = float(act.get("t", 0.0)) + dt
	match String(act.get("type", "")):
		"hold":
			_step_hold(dt)
		"dash":
			_step_dash()
		"warp":
			_step_warp()
		"jump":
			if float(act["t"]) > 80.0 and pos.z <= 0.0 and vel.z <= 0.0:
				act = {}
				cur_atk = null
				vel.x = 0.0
				to_state(State.STAY)
				gap_left = atk_gap_ms


## 模块接管动作结束事件时返回 true。
func _act_ani_end() -> bool:
	match String(act.get("type", "")):
		"warp":
			if act.get("phase", "") == "cast":
				act["phase"] = "hide"
				act["t"] = 0.0
				alpha = 0.0
				invincible_ms = float(_mv(act["m"], "after_appear_time", 800)) + 200.0
				cur_atk = null
				state = State.SKILL   # 隐身期间不决策、不受击（无敌）
				return true
		"jump":
			if pos.z > 0.0:
				ani.hold()   # 空中停在最后一帧，落地再结束
				return true
		"dash":
			if act.get("phase", "") != "end":
				return true
		"hold":
			if act.get("phase", "") == "hold":
				return true
	return false


# ---------------------------------------------------------------- [throw attack]
## 投射物 = obj（动作 + 攻击信息），每个投射物按各自 .ptl 运动：straight line（v1 px/s）、sin（v1 振幅 / v2 周期）、stop；
## [life time] 后消失；obj [piercing power] ≥ 1000 时穿透；obj [object destroy condition] 追加的物件在消失处生成。
func _do_throw(m: Dictionary) -> void:
	var obj := String(m.get("obj", ""))
	if obj == "":
		return
	var od := DnfData.obj(cid, obj)
	var n := int(_mv(m, "passive_object_number", 1))
	var xs: Array = m.get("passive_object_start_x_cood", [0])
	var ys: Array = m.get("passive_object_start_y_cood", [0])
	var zs: Array = m.get("passive_object_start_z_cood", [0])
	var mv: Array = m.get("move", [])
	var pierce := float(od.get("piercing_power", 0)) >= 1000.0
	var adds: Array = od.get("destroy_add", [])
	for k in n:
		var mk: Dictionary = mv[k] if k < mv.size() and mv[k] is Dictionary else {}
		var vel3 := Vector3(_axis_speed(mk, "x"), _axis_speed(mk, "y"), _axis_speed(mk, "z"))
		var p := {"vel": vel3, "life_ms": float(mk.get("life_ms", 1500.0)), "pierce": pierce,
			"pct": 100.0 * (1.0 + float(tags.get("atk_bonus_pct", 0.0)) / 100.0)}
		var zax: Dictionary = mk.get("z", {})
		var off := Vector3(float(xs[mini(k, xs.size() - 1)]), float(ys[mini(k, ys.size() - 1)]), float(zs[mini(k, zs.size() - 1)]))
		if String(zax.get("type", "")) == "sin":
			var amp := float(zax.get("v1", 0.0))
			var per := maxf(1.0, float(zax.get("v2", 1000.0)))
			var z0 := pos.z + off.z
			p["on_update"] = func(o, _dt): o.pos.z = z0 + amp * sin(TAU * o.t_ms / per)
		if not adds.is_empty():
			var me := self
			p["on_end"] = func(o):
				if is_instance_valid(me) and not me.removed:
					me.spawn_object(String(adds[0]), Vector3((o.pos.x - me.pos.x) * me.facing, o.pos.y - me.pos.y, o.pos.z - me.pos.z), {"pierce": true})
		spawn_object(obj, off, p)


static func _axis_speed(mk: Dictionary, ax: String) -> float:
	var a: Dictionary = mk.get(ax, {})
	return float(a.get("v1", 0.0)) if String(a.get("type", "")) == "straight line" else 0.0


# ---------------------------------------------------------------- [counter attack]
## 受击时按几率立即反击（[damage type] approach attack = 只对近身攻击，all attack = 任意攻击）。
func _try_counter(attacker) -> void:
	if not act.is_empty() or pos.z > 1.0 or state not in [State.HIT, State.STAY, State.MOVE]:
		return
	for m in _mods("counter"):
		var dt := String(_mv(m, "damage_type", "")).strip_edges()
		if dt.contains("approach") and (attacker == null or not is_instance_valid(attacker) \
				or absf(attacker.pos.x - pos.x) > float(monster_cfg()["counter_approach_px"])):
			continue
		if not world.roll(float(_mv(m, "probability", 0))):
			continue
		var e := attack_entry(int(_mv(m, "attack_index", 0)))
		if e.is_empty():
			continue
		hitstun_ms = 0.0
		state = State.STAY
		use_attack(e, attacker if attacker != null and is_instance_valid(attacker) else target)
		return


# ---------------------------------------------------------------- [hold attack]（抓取；咬住类族脚本也用它）
## 出招动作攻击框碰到可抓取的敌人 → 抓住，播 etc 第 [animation index] 个动作循环，目标放在 [offset]（x, z）处；
## 持续 rand([min hold], [max hold]) × hold_unit_ms（估），期间每 hold_tick_ms 结算一次（hold_tick_pct%），放开时结算一次并击倒。
## 族脚本可在模块里加 unit = "loop"（按动作循环次数计）、release_anim（放开时播的 etc 下标）、tick_pct / final_pct。
func _step_hold(dt: float) -> void:
	var m: Dictionary = act["m"]
	var cfg := monster_cfg()
	match String(act.get("phase", "")):
		"try":
			if state != State.ATTACK:
				act = {}
				return
			var g = find_grab_target()
			if g == null and target != null and is_instance_valid(target) and ani.progress() > 0.4 \
					and absf(target.pos.x - pos.x) < 60.0 and absf(target.pos.y - pos.y) < 15.0 and not ani.has_atk():
				g = target if target.can_be_grabbed() else null   # 抓取动作没有攻击框：近身直接判定（估）
			if g != null and grab(g):
				var lo := int(_mv(m, "min_hold", 10))
				var hi := maxi(lo, int(_mv(m, "max_hold", lo)))
				var n: int = world.rng.randi_range(lo, hi)
				act["phase"] = "hold"
				act["t"] = 0.0
				act["target"] = g
				act["loops"] = n
				act["dur"] = n * float(m.get("unit_ms", [cfg["hold_unit_ms"]])[0]) if String(m.get("unit", ["time"])[0]) == "time" else INF
				act["tick"] = 0.0
				state = State.SKILL
				var hm := motion("etc", int(_mv(m, "animation_index", 0)))
				if hm != "":
					play_ani(hm, "attack")
				ani.loop = true
				_hold_place(g)
		"hold":
			var g = act.get("target")
			if g == null or not is_instance_valid(g) or g.hp <= 0.0 or g.grabbed_by != self:
				_end_hold(false)
				return
			_hold_place(g)
			if String(m.get("unit", ["time"])[0]) == "loop":
				if ani.index == 0 and int(act.get("last_idx", -1)) != 0:   # 每循环一次咬一口
					act["loops"] = int(act["loops"]) - 1
					_hold_tick(g, m)
				act["last_idx"] = ani.index
				if int(act["loops"]) <= 0:
					_end_hold(true)
			else:
				act["tick"] = float(act["tick"]) + dt
				if float(act["tick"]) >= float(cfg["hold_tick_ms"]):
					act["tick"] = 0.0
					_hold_tick(g, m)
				if float(act["t"]) >= float(act["dur"]):
					_end_hold(true)
		"release":
			if float(act["t"]) > ani.total_ms() / maxf(0.01, ani.speed) or not ani.is_valid():
				act = {}
				to_state(State.STAY)
				gap_left = atk_gap_ms


func _hold_place(g) -> void:
	var off: Array = act["m"].get("offset", [40, 0])
	hold_target(g, Vector3(float(off[0]), 0.0, float(off[1]) if off.size() > 1 else 0.0))


func _hold_tick(g, m: Dictionary) -> void:
	var e: Dictionary = cur_entry.duplicate()
	e["pct"] = float(m.get("tick_pct", [monster_cfg()["hold_tick_pct"]])[0])
	e["hitstun_ms"] = 400.0
	hit_target(g, e)
	if m.has("on_tick") and behavior != null:
		behavior.on_hold_tick(self, g)


## 放开抓住的目标；final = 正常结束（结算一次并击倒，播放开动作）。
func _end_hold(final: bool) -> void:
	var g = act.get("target")
	var m: Dictionary = act.get("m", {})
	if g != null and is_instance_valid(g) and g.grabbed_by == self:
		var info: DnfAttackInfo = null
		if final:
			info = _make_info(cur_entry)
			_apply_entry(info, cur_entry)
			info.power_pct = float(m.get("final_pct", [100.0])[0])
			info.reaction = "down"
		release_target(g, info)
	if final and m.has("release_anim") and motion("etc", int(m["release_anim"][0])) != "":
		state = State.ATTACK
		play_ani(motion("etc", int(m["release_anim"][0])), "attack")
		ani.loop = false
		act = {"type": "hold", "phase": "release", "t": 0.0, "m": m}
		return
	act = {}
	if hp > 0.0 and state in [State.SKILL, State.ATTACK]:
		to_state(State.STAY)
		gap_left = atk_gap_ms


# ---------------------------------------------------------------- [dash attack]
## 蓄力 [dash ready time]（etc 第 [animation first index] 个动作）→ 冲撞 [dash time]（下一个 etc 动作，速度 first→last speed，
## × dash_speed_scale 估，带该招攻击信息）→ 收招（再下一个 etc 动作，没有就直接结束）。
func _start_dash(m: Dictionary, e: Dictionary) -> void:
	pending.clear()
	act = {"type": "dash", "phase": "ready", "t": 0.0, "m": m, "e": e}
	cur_atk = null
	var r := motion("etc", int(_mv(m, "animation_first_index", 0)))
	if r != "":
		play_ani(r, "attack")
		ani.loop = true


func _step_dash() -> void:
	var m: Dictionary = act["m"]
	var first := int(_mv(m, "animation_first_index", 0))
	match String(act["phase"]):
		"ready":
			vel.x = 0.0
			if float(act["t"]) >= float(_mv(m, "dash_ready_time", 800)):
				act["phase"] = "dash"
				act["t"] = 0.0
				var r := motion("etc", first + 1)
				if r != "":
					play_ani(r, "attack")
					ani.loop = true
				var lst: Array = mob.get("attack_info", [])
				var rel := String(lst[cur_idx]) if cur_idx < lst.size() and lst[cur_idx] != null else ""
				cur_atk = set_attack(rel) if rel != "" else _make_info(act["e"])
				_apply_entry(cur_atk, act["e"])
		"dash":
			var dur := maxf(1.0, float(_mv(m, "dash_time", 1000)))
			var u := clampf(float(act["t"]) / dur, 0.0, 1.0)
			var sp := lerpf(float(_mv(m, "first_speed", 100)), float(_mv(m, "last_speed", 200)), u) * float(monster_cfg()["dash_speed_scale"])
			vel.x = facing * sp
			if float(act["t"]) >= dur:
				vel.x = 0.0
				cur_atk = null
				var r := motion("etc", first + 2)
				if r != "":
					act["phase"] = "end"
					play_ani(r, "attack")
					ani.loop = false
				else:
					act = {}
					to_state(State.STAY)
					gap_left = atk_gap_ms


# ---------------------------------------------------------------- [warp attack]
## 施法动作播完 → 隐身（无敌）[after appear time] → 出现在目标身后（style 1）/ 身前（style 2）[target offset] 处
## → 立刻接 [after attack] 那一招。冷却 = [cool time]（_setup_monster 写进该招 cd_ms）。
func _step_warp() -> void:
	if act.get("phase", "") != "hide":
		return
	var m: Dictionary = act["m"]
	if float(act["t"]) < float(_mv(m, "after_appear_time", 800)):
		return
	var t = act.get("target")
	if t == null or not is_instance_valid(t) or t.hp <= 0.0:
		t = _pick_target()
	alpha = 1.0
	act = {}
	if t == null:
		to_state(State.STAY)
		return
	var off := float(_mv(m, "target_offset", 50))
	var side := -float(t.facing) if int(_mv(m, "warp_style", 1)) == 1 else float(t.facing)
	pos = Vector3(t.pos.x + side * off, t.pos.y, 0.0)
	if world:
		var r: Rect2 = world.stage_rect
		pos.x = clampf(pos.x, r.position.x, r.end.x)
	facing = int(signf(t.pos.x - pos.x)) if t.pos.x != pos.x else facing
	state = State.STAY
	var e := attack_entry(int(_mv(m, "after_attack", 0)))
	if not e.is_empty():
		use_attack(e, t)


# ---------------------------------------------------------------- 跳攻（[jumpattack motion]，骷髅等）
## 选中的招就是跳攻动作时：按 [jump power] 起跳（× JUMP_VZ_PER_POWER）跳向目标，空中带 [jumpattack info]，落地结束。
func _start_jump(e: Dictionary, t) -> void:
	pending.clear()
	var jp = mob.get("jump_power", 350)
	var vz := float(jp[0] if jp is Array else jp) * DnfConst.JUMP_VZ_PER_POWER
	var air := 2.0 * vz / maxf(1.0, DnfConst.GRAVITY)
	var dx: float = (t.pos.x - pos.x) if t != null else facing * 150.0
	vel.z = vz
	vel.x = clampf(dx / maxf(0.1, air), -float(monster_cfg()["jump_vx_max"]), float(monster_cfg()["jump_vx_max"]))
	vel.y = clampf((t.pos.y - pos.y) / maxf(0.1, air), -120.0, 120.0) if t != null else 0.0
	var ji: Array = mob.get("jumpattack_info", [])
	if not ji.is_empty() and ji[0] != null:
		cur_atk = set_attack(String(ji[0]))
		_apply_entry(cur_atk, e)
	act = {"type": "jump", "t": 0.0}
