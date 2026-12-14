class_name DnfStatus
extends RefCounted
## 角色身上的限时效果：异常状态、buff / debuff、定时回调。每个角色一份（DnfCharacter.status）。
##
## 异常状态（原版 [ATTACK INFO] 的状态类型；几率、持续时间、伤害由技能 [level info] 给出，技能命中时调用 apply）：
##   stun 眩晕 / freeze 冰冻 / hold 束缚：不能行动（进入受击硬直，冰冻时动作定格）；霸体时不生效（估）
##   slow 减速：params.move / attack / cast 为减少的百分比
##   burn 灼烧 / poison 中毒 / bleeding 出血：每 DOT_INTERVAL_MS 造成 params.dmg 固定伤害（不触发受击动作）
##   lightning 感电：持续期间每次受到攻击，额外受到 params.dmg 伤害
## 持续伤害数值（apply 时换算一次）：
##   - 技能给出的 params.dmg 是原版“固定伤害”：灼烧 / 中毒 / 出血为整段持续时间的总伤害（估：与 activestatustable
##     “按持续时间给总量”同一口径），按跳数 floor(ms / DOT_INTERVAL_MS) 均分；感电为每次受击的伤害。
##     有施加者时与技能固定伤害走同一通道放大：dmg × 施加者攻击力（物理 / 魔法取较高者，含加成）/ FIXED_ATK_DIV × DOT_SCALE（估）；
##     无施加者（地图毒池等）不放大。召唤物施加时用召唤物自己的攻击力（已按 SUMMON_ATK_RATIO 折算）。
##   - 只给了等级（params.level）没给 dmg 时，按原版 etc/activestatustable.etc [active status power 1]（每级, 基础）
##     算出表里持续秒数内的总伤害，按秒分摊；这是原版的绝对值，不再放大（估：对“每级, 基础”的理解；地图毒池也走这条）。
##   blind 失明：params.vision / hit 为减少视野、命中的百分比（hit 计入 DnfCharacter.hit_rate，参与 MISS 判定）
## 异常状态抗性：apply 时按 DnfCharacter.status_resist 抵抗（_resisted，估）。
## 同类状态重复施加时刷新时间，参数取较大值。
## 画面表现（效果层着色、状态动画、粒子）在 scripts/render/status_fx.gd，只读 effects。
##
## buff / debuff：add_buff(key, ms, deltas)，deltas 写入 owner.mods：
##   键名以 _rate 结尾的按倍率相乘（move_rate 0.8 = 移速 -20%），bool 置 true，其它数值相加；到期或驱散时还原。
##   同 key 重复施加先还原旧的再加新的（刷新，不叠加）。debuff=true 的是减益（驱散魔法只清 buff）。

const LOCKS := ["stun", "freeze", "hold"]
const DOTS := ["burn", "poison", "bleeding"]
const DOT_INTERVAL_MS := 1000.0       # 估：持续伤害间隔
## activestatustable [active status power 1] 的（每级, 基础）与 [active status duration]（秒）
const TABLE_POWER := {"poison": Vector2(5, 1500), "burn": Vector2(5, 1350), "bleeding": Vector2(3, 900), "lightning": Vector2(9, 900)}
const TABLE_DURATION_S := {"poison": 7.0, "burn": 7.0, "bleeding": 10.0, "lightning": 15.0}
const LIGHTNING_TABLE_HITS := 10.0   # 估：只给等级的感电，表里总伤害按 10 次受击分摊

var owner                    # DnfCharacter
var effects := {}            # kind -> {ms, total, params, src, acc}
var buffs := {}              # key -> {ms, deltas, debuff, applied}
var timers: Array = []       # [{ms, cb, key}]


func _init(o = null) -> void:
	owner = o


# ------------------------------------------------------------------ 异常状态
func apply(kind: String, ms: float, params := {}, src = null) -> bool:
	if ms <= 0.0 or owner == null or owner.state == DnfCharacter.State.DEAD:
		return false
	if kind in LOCKS and owner.is_super_armor():
		return false
	if _resisted(kind, src):
		return false
	if kind in DOTS or kind == "lightning":
		params = _scaled_dot_params(kind, ms, params, src)
	var e: Dictionary = effects.get(kind, {})
	if e.is_empty():
		e = {"ms": ms, "total": ms, "params": params.duplicate(), "src": src, "acc": 0.0}
		effects[kind] = e
	else:
		e["ms"] = maxf(e["ms"], ms)
		e["total"] = maxf(e["total"], ms)
		e["src"] = src
		for k in params:
			e["params"][k] = maxf(float(e["params"].get(k, 0.0)), float(params[k]))
	match kind:
		"slow":
			var p: Dictionary = e["params"]
			add_buff("_slow", ms, {"move_rate": 1.0 - float(p.get("move", 0.0)) / 100.0,
				"attack_rate": 1.0 - float(p.get("attack", 0.0)) / 100.0,
				"cast_rate": 1.0 - float(p.get("cast", 0.0)) / 100.0}, true)
		"stun", "freeze", "hold":
			owner.on_locked(kind, ms)
	return true


## 异常状态抗性（估）：被施加时按 抗性 × 0.1% 的几率抵抗（1000 = 免疫，与原版怪物 [xxx resistance] 1000 = 免疫一致），
## 等效于 实际几率 = 技能几率 × (1 − 抗性 / 1000)。抗性 = DnfCharacter.status_resist(kind)（全异常 status_resist + 单项 <kind>_resist）。
## 原版 etc/activestatustable.etc 只有持续时间与威力表、没有抗性公式，这里按 DNF 常识估。自己给自己施加的不判；抗性为 0 时不消耗随机数。
func _resisted(kind: String, src) -> bool:
	if src == owner or not owner.has_method("status_resist") or owner.world == null:
		return false
	var r: float = owner.status_resist(kind)
	return r > 0.0 and owner.world.roll(r / 10.0)


## 持续伤害数值换算（见文件头）。返回新字典，不改调用方的参数。
func _scaled_dot_params(kind: String, ms: float, params: Dictionary, src) -> Dictionary:
	var p := params.duplicate()
	if p.has("dmg"):
		var d := float(p["dmg"])
		var atk := _src_attack(src)
		if atk > 0.0:
			d = DnfWorld.fixed_part(atk, d) * DnfConst.DOT_SCALE
		if kind in DOTS:   # 总伤害 → 每跳
			d /= maxf(1.0, floorf(ms / DOT_INTERVAL_MS))
		p["dmg"] = d
	elif p.has("level") and TABLE_POWER.has(kind):
		var pw: Vector2 = TABLE_POWER[kind]
		var total := pw.x * float(p["level"]) + pw.y
		p["dmg"] = total / (LIGHTNING_TABLE_HITS if kind == "lightning" else maxf(1.0, TABLE_DURATION_S[kind]))
	return p


## 施加者攻击力：物理 / 魔法取较高者（含攻击力加成）；不是角色（地图物件、无施加者）返回 0。
static func _src_attack(src) -> float:
	if src == null or not is_instance_valid(src) or not src.has_method("stat"):
		return 0.0
	var phys: float = src.stat("physical attack") * (1.0 + src.atk_pct(false) / 100.0)
	var mag: float = src.stat("magical attack") * (1.0 + src.atk_pct(true) / 100.0)
	return maxf(phys, mag)


func has(kind: String) -> bool:
	return effects.has(kind)


func remaining(kind: String) -> float:
	return float(effects.get(kind, {}).get("ms", 0.0))


func param(kind: String, key: String, default := 0.0) -> float:
	return float(effects.get(kind, {}).get("params", {}).get(key, default))


func locked() -> bool:
	for k in LOCKS:
		if effects.has(k):
			return true
	return false


## 有任何异常状态（流心:刺等“对异常状态敌人增伤”用）。
func abnormal() -> bool:
	return not effects.is_empty()


func clear(kind: String) -> void:
	if not effects.has(kind):
		return
	effects.erase(kind)
	if kind == "slow":
		remove_buff("_slow")
	if kind in LOCKS and not locked():
		owner.on_unlocked(kind)


func clear_all() -> void:
	for k in effects.keys():
		clear(k)


# ------------------------------------------------------------------ buff / debuff
func add_buff(key: String, ms: float, deltas: Dictionary, debuff := false) -> void:
	remove_buff(key)
	var applied := {}
	for k in deltas:
		var v = deltas[k]
		if v is bool:
			applied[k] = owner.mods.get(k, null)
			owner.mods[k] = v
		elif String(k).ends_with("_rate"):
			owner.mods[k] = float(owner.mods.get(k, 1.0)) * float(v)
		else:
			owner.mods[k] = float(owner.mods.get(k, 0.0)) + float(v)
	buffs[key] = {"ms": ms, "total": ms, "deltas": deltas.duplicate(), "debuff": debuff, "applied": applied}


func has_buff(key: String) -> bool:
	return buffs.has(key)


## 层数（HUD 角标用，可选）：叠层类 buff 在 add_buff 之后调用，例如暴走叠层、波动印数。只影响显示。
func set_buff_stacks(key: String, n: int) -> void:
	if buffs.has(key):
		buffs[key]["stacks"] = n


const HUD_PERMANENT_MS := 600000.0   # 剩余超过 10 分钟的视为常驻（波动刻印等），HUD 不画倒计时
const HUD_MIN_MS := 1000.0           # 总时长不足 1 秒的瞬时内部 buff（判定用的暴击 / 霸体）不显示

## HUD 用的只读快照：异常状态 + buff / debuff，按剩余时间升序（常驻排最后）。不改任何状态。
## 每项 {kind: "status" / "buff", key, ms, total, debuff, stacks, deltas}。
## 下划线开头的内部 buff 不列出（_slow 由异常状态 slow 表示），只保留地图妖精给的 _fairy_*。
func hud_entries() -> Array:
	var out: Array = []
	for k in effects:
		var e: Dictionary = effects[k]
		out.append({"kind": "status", "key": k, "ms": float(e["ms"]), "total": float(e["total"]), "debuff": true,
			"stacks": 0, "deltas": {}})
	for k in buffs:
		var b: Dictionary = buffs[k]
		var key := String(k)
		if key.begins_with("_") and not key.begins_with("_fairy_"):
			continue
		var total := float(b.get("total", b["ms"]))
		if total < HUD_MIN_MS:
			continue
		out.append({"kind": "buff", "key": key, "ms": float(b["ms"]), "total": total, "debuff": bool(b["debuff"]),
			"stacks": int(b.get("stacks", 0)), "deltas": b["deltas"]})
	out.sort_custom(func(a, b): return _hud_sort_ms(a) < _hud_sort_ms(b))
	return out


static func _hud_sort_ms(e: Dictionary) -> float:
	var ms := float(e["ms"])
	return ms if ms <= HUD_PERMANENT_MS else 1.0e12


func remove_buff(key: String) -> void:
	if not buffs.has(key):
		return
	var b: Dictionary = buffs[key]
	buffs.erase(key)
	for k in b["deltas"]:
		var v = b["deltas"][k]
		if v is bool:
			var old = b["applied"].get(k)
			if old == null:
				owner.mods.erase(k)
			else:
				owner.mods[k] = old
		elif String(k).ends_with("_rate"):
			owner.mods[k] = float(owner.mods.get(k, 1.0)) / maxf(0.0001, float(v))
			if absf(float(owner.mods[k]) - 1.0) < 0.000001:
				owner.mods.erase(k)
		else:
			owner.mods[k] = float(owner.mods.get(k, 0.0)) - float(v)
			if absf(float(owner.mods[k])) < 0.000001:
				owner.mods.erase(k)  # 还原后归零就删除（技能用 mods.has() 判断 buff 是否存在）


## 驱散：debuffs=false 清所有 buff（驱散魔法），true 清所有减益与异常状态。
func dispel(debuffs := false) -> void:
	for k in buffs.keys():
		if bool(buffs[k]["debuff"]) == debuffs and not String(k).begins_with("_"):
			remove_buff(k)
	if debuffs:
		clear_all()


# ------------------------------------------------------------------ 定时回调
## ms 毫秒后调用 cb；key 非空时同 key 的旧计时器先立即执行并移除（buff 刷新用）。
func add_timer(ms: float, cb: Callable, key := "") -> void:
	if key != "":
		for t in timers.duplicate():
			if t["key"] == key:
				timers.erase(t)
				if t["cb"].is_valid():
					t["cb"].call()
	timers.append({"ms": ms, "cb": cb, "key": key})


func has_timer(key: String) -> bool:
	for t in timers:
		if t["key"] == key:
			return true
	return false


# ------------------------------------------------------------------ 每逻辑帧
func tick(dt: float) -> void:
	for t in timers.duplicate():
		t["ms"] -= dt
		if t["ms"] <= 0.0:
			timers.erase(t)
			if t["cb"].is_valid():
				t["cb"].call()
	for k in buffs.keys():
		if not buffs.has(k):
			continue
		buffs[k]["ms"] -= dt
		if buffs[k]["ms"] <= 0.0:
			remove_buff(k)
	for kind in effects.keys():
		if not effects.has(kind):
			continue
		var e: Dictionary = effects[kind]
		e["ms"] -= dt
		if kind in DOTS:
			e["acc"] += dt
			while e["acc"] >= DOT_INTERVAL_MS:
				e["acc"] -= DOT_INTERVAL_MS
				owner.take_dot(kind, int(e["params"].get("dmg", 0.0)), e["src"])
		if e["ms"] <= 0.0:
			clear(kind)


## 被击中时（受击结算后）由角色调用：感电的追加伤害。
func on_hit_taken() -> void:
	if effects.has("lightning"):
		var e: Dictionary = effects["lightning"]
		owner.take_dot("lightning", int(e["params"].get("dmg", 0.0)), e["src"])

