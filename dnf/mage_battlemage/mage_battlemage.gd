extends "res://dnf/mage_elementalist/mage_elementalist.gd"
## 战斗法师（女魔法师 growtype 3，觉醒：贝亚娜斗神 / 变身贝亚娜）职业脚本。
## 继承元素师脚本（魔法师通用跑攻保持帧处理）；本职业专属：
##
## 1) 龙花霸（被动 1 enablefinishattack，决斗场 Lv1）：“魔斗士特有的武器术，可以改变所有普通攻击动作”——
##    普攻 1~3 段换成原版 battlemageattack1~3.ani + attackinfo/battlemageattack1~3.atk（伤害仍按普攻 100% + damage bonus）。
##
## 2) 炫纹（被动 5~9 chaserdefault / fire / water / dark / light，决斗场 Lv21）：
##    生成：原版说明——[普通攻击的最后一击] 命中生成无属性炫纹，[落花掌]=火、[龙牙]=冰、[圆舞棍]=暗、[天击]=光。
##          按命中的攻击信息 source 判断（attack3 / handstrike / thrust / pokethrow / upperswing）。
##    物件：passiveobject/character/mage/chaser<属性>.obj（appear → stay 循环 → disappear；attack 动作有攻击框，chaserbomb 爆炸）。
##          存在时间 = 被动 prop(0)（30 秒）；最多 CHASER_MAX 个（估：被动 [static data] 第 1 列 = 7），超出时最旧的消失。
##          环绕：在身后上方绕圈（估：半径 / 高度 / 周期，原版由程序控制）。
##    发射：炫纹发射（39 chaserlaunch，快捷栏）把最旧的一个射向“最后一次直接攻击命中的敌人”（LAUNCH_WINDOW_MS 内，估），
##          没有时射向前方最近的敌人。飞行时间 = 炫纹发射 prop(0)（0.35 秒）。命中：属性魔法固定伤害
##          （被动 prop(2) 普通 / prop(4) 大 / prop(6) 超大，走 fixed_part 通道），并给自己 20 秒（被动 buff 持续时间）属性 buff：
##            无属性 移速 +prop(7)%；火 力量 / 智力 +prop(8) / prop(10)（估：10 点 ≈ 1% 物攻 / 魔攻）；
##            冰 物防 +prop(12)，并按 prop(7) 几率减速敌人 prop(8) 秒（移速 −prop(9)%、攻速 −prop(10)%）；
##            暗 物理 / 魔法暴击率 +prop(8)%；光 攻速 +prop(8)%。同属性 buff 重复命中刷新时间不叠加。
##    大小：超大炫纹按自动炫纹的几率生成（大炫纹的来源——炫纹融合等——决斗场没有，未用）；画面与判定按被动的大小比率缩放。
##
## 3) 变身贝亚娜（觉醒 83 bellatrix）期间：动作换成原版 animation/bellatrix/*none.ani（单图精灵 supergirl），
##    普攻 / 跑攻 / 跳攻换成 bellatrix*.atk 的固定伤害；只能用苍天击（Z）/ 天地碎霸（←→ + Z），其它技能禁用。见 skills/bellatrix.gd。

const CHASER_ELEMS := ["default", "fire", "water", "dark", "light"]
const CHASER_SOURCES := {"attack3": "default", "handstrike": "fire", "thrust": "water", "pokethrow": "dark", "upperswing": "light"}
const CHASER_MAX := 7               # 估：炫纹被动 [static data] 第 1 列
const ORBIT_R := 42.0               # 估：环绕半径
const ORBIT_DEPTH := 0.35           # 估：纵深压扁
const ORBIT_Z := 105.0              # 估：环绕高度（头顶附近）
const ORBIT_BACK := 22.0            # 估：环绕中心在身后
const ORBIT_MS := 2600.0            # 估：环绕周期
const LAUNCH_WINDOW_MS := 1200.0    # 估：直接攻击命中后可发射的时间窗口
const STR_PER_PCT := 10.0           # 估：力量 / 智力 10 点 ≈ 1% 物攻 / 魔攻（与驱魔师同口径）

const BELL_MOTIONS := {"waiting": "animation/bellatrix/staynone", "move": "animation/bellatrix/movenone",
	"jump": "animation/bellatrix/jumpnone", "jumpattack": "animation/bellatrix/jumpattacknone",
	"dashattack": "animation/bellatrix/dashattacknone", "sit": "animation/bellatrix/sitnone",
	"buff": "animation/bellatrix/buffnone", "simple_move": "animation/bellatrix/movenone",
	"simple_rest": "animation/bellatrix/staynone", "rest": "animation/bellatrix/staynone"}

var chasers: Array = []             # [{elem, size, obj}]，最旧的在前
var last_chaser_elem := ""
var last_direct_target = null
var last_direct_ms := -1e9
var bellatrix_on := false
var bell: DnfSkill = null           # 变身贝亚娜技能对象（变身期间处理苍天击 / 天地碎霸 / 受击护盾）


func setup(class_id: String, w, team_id: int) -> void:
	super.setup(class_id, w, team_id)
	hit_landed.connect(_on_hit_landed)


# ================================================================== 属性 / buff 工具
func stat(name: String, default := 0.0) -> float:
	var add: Dictionary = mods.get("stat_add", {})
	return super.stat(name, default) + float(add.get(name, 0.0))


func add_stat(name: String, v: float) -> void:
	var add: Dictionary = mods.get("stat_add", {})
	add[name] = float(add.get(name, 0.0)) + v
	mods["stat_add"] = add


## 限时 buff（重复施放刷新时间、不叠加）。values 里的 stat_<名> 写进 stat_add，其余写 mods。
func set_buff(key: String, values: Dictionary, ms: float) -> void:
	var bk := "buff_" + key
	var mod_vals := {}
	for k in values:
		if String(k).begins_with("stat_"):
			continue
		mod_vals[k] = values[k]
	status.add_buff(bk, ms, mod_vals)
	var stat_vals := {}
	for k in values:
		if String(k).begins_with("stat_"):
			stat_vals[String(k).substr(5)] = float(values[k])
	if stat_vals.is_empty():
		return
	var st_key := "stat_" + key
	var prev: Dictionary = mods.get("_stat_buffs", {})
	if prev.has(st_key):   # 刷新：先撤旧加成
		for s in prev[st_key]:
			add_stat(s, -float(prev[st_key][s]))
	for s in stat_vals:
		add_stat(s, stat_vals[s])
	prev[st_key] = stat_vals
	mods["_stat_buffs"] = prev
	var me = self
	status.add_timer(ms, func():
		var p: Dictionary = me.mods.get("_stat_buffs", {})
		if p.has(st_key):
			for s in p[st_key]:
				me.add_stat(s, -float(p[st_key][s]))
			p.erase(st_key), "statbuff_" + key)


# ================================================================== 普攻（龙花霸 / 贝亚娜）
func motion(name: String, idx := 0) -> String:
	if bellatrix_on:
		if name == "attack":
			return "animation/bellatrix/attack%dnone" % (idx + 1)
		if BELL_MOTIONS.has(name):
			return BELL_MOTIONS[name]
	return super.motion(name, idx)


func attack_info_rel(name: String, idx := 0) -> String:
	if bellatrix_on:
		match name:
			"attack":
				return "attackinfo/bellatrixattack%d" % (idx + 1)
			"dashattack":
				return "attackinfo/bellatrixdashattack"
			"jumpattack":
				return "attackinfo/bellatrixjumpattack"
	elif name == "attack" and has_skill("enablefinishattack"):
		return "attackinfo/battlemageattack%d" % (idx + 1)
	return super.attack_info_rel(name, idx)


func start_attack(i: int) -> void:
	super.start_attack(i)
	if not bellatrix_on and has_skill("enablefinishattack"):
		# 龙花霸：换成战斗法师专属的 3 段武器术（攻击信息已由 attack_info_rel 换成 battlemageattack*）
		play_ani("animation/battlemageattack%d" % (i + 1), "attack")
		_set_basic_attack(attack_info_rel("attack", i), "attack%d" % (i + 1))


func _set_basic_attack(rel: String, source: String) -> void:
	super._set_basic_attack(rel, source)
	if bellatrix_on and cur_atk != null and bell != null:
		cur_atk.power(0.0, bell.basic_fixed(source))   # 贝亚娜普攻是固定伤害


# ================================================================== 变身期间：只能用苍天击 / 天地碎霸
func _try_skills() -> bool:
	if bellatrix_on and bell != null:
		return bell.try_bellatrix_skill()
	return super._try_skills()


func pre_take_hit(hit: Dictionary) -> void:
	super.pre_take_hit(hit)
	if bellatrix_on and bell != null:
		bell.absorb_hit(hit)


# ================================================================== 炫纹
func _on_hit_landed(target, info, _dmg) -> void:
	if info == null:
		return
	var src := String(info.source)
	if src.begins_with("chaser"):
		return
	last_direct_target = target
	last_direct_ms = now_ms()
	if bellatrix_on:
		if src == "attack3" and bell != null:
			bell.bell_chaser(target)   # 贝亚娜炫纹（估：普攻第 3 击命中时发射）
		return
	if CHASER_SOURCES.has(src):
		var elem: String = CHASER_SOURCES[src]
		if has_skill("chaser" + elem):
			add_chaser(elem)
	# 自动炫纹期间：普攻 / 直接攻击型技能命中有几率多生成一个
	var auto = skill("chaserautocreate")
	if auto != null and mods.has("chaser_auto"):
		var pct: float = auto.prop(2, 4.0) if src.begins_with("attack") or src in ["dashattack", "jumpattack"] else auto.prop(3, 8.0)
		if world != null and world.roll(pct):
			add_chaser(last_chaser_elem if last_chaser_elem != "" else "default")


## 生成一个炫纹（elem: default/fire/water/dark/light；size: 0 普通 / 1 大 / 2 超大）。
func add_chaser(elem: String, size := 0) -> void:
	var ps = skill("chaser" + elem)
	if ps == null:
		ps = skill("chaserdefault")
		elem = "default"
	if ps == null:
		return
	last_chaser_elem = elem
	while chasers.size() >= CHASER_MAX:
		_drop_chaser(chasers[0])
	var life := ps.prop(0, 30.0) * 1000.0
	var o := spawn_object("po/chaser" + elem, Vector3(-ORBIT_BACK * facing, 0, ORBIT_Z), {"life_ms": life})
	o.info = null   # 环绕时不造成伤害
	var sc := ps.prop(1 + size * 2, 114.0) / 100.0
	o.draw_scale = Vector2(sc, sc)
	var c := {"elem": elem, "size": size, "obj": o}
	chasers.append(c)
	var me = self
	o.on_update_cb = func(obj, _dt): me._chaser_orbit(obj, c)
	o.on_end_cb = func(_obj): me.chasers.erase(c)


## 炫纹物件的 [etc motion]：0 环绕（stay）、1 消失、2 攻击（暗属性的动作名带 1 / 2 后缀，所以从 obj 里取）。
func _chaser_motion(elem: String, idx: int) -> String:
	var m: Array = DnfData.obj(cid, "po/chaser" + elem).get("motions", {}).get("etc motion", [])
	return String(m[idx]) if idx < m.size() else ""


func _chaser_orbit(o, c: Dictionary) -> void:
	if c.get("launched", false):
		return
	if o.vars.get("appearing", true) and o.ani.finished:
		o.vars["appearing"] = false
		o.set_motion(_chaser_motion(c["elem"], 0))
		o.ani.loop = true
	var i := chasers.find(c)
	var n := maxi(1, chasers.size())
	var a := TAU * float(i) / float(n) + TAU * float(world.now_ms if world else 0.0) / ORBIT_MS
	o.pos = pos + Vector3(-ORBIT_BACK * facing + cos(a) * ORBIT_R, sin(a) * ORBIT_R * ORBIT_DEPTH, ORBIT_Z + sin(a) * 8.0)
	o.facing = facing


func _drop_chaser(c: Dictionary) -> void:
	chasers.erase(c)
	var o = c.get("obj")
	if o != null and is_instance_valid(o) and not o.dead:
		o.kill()


## 消耗最旧的 n 个炫纹（变身贝亚娜）；不足时返回 false 且不消耗。
func consume_chasers(n: int) -> bool:
	if chasers.size() < n:
		return false
	for i in n:
		var c: Dictionary = chasers[0]
		var o = c["obj"]
		chasers.remove_at(0)
		if is_instance_valid(o) and not o.dead:
			world.play_fx("passiveobject/character/mage/" + _chaser_motion(c["elem"], 1).trim_prefix("po/") + ".ani", o.pos, facing)
			o.kill()
	return true


## 发射一个炫纹（最旧的）飞向目标；飞行时间 fly_ms。返回是否发射。
func launch_chaser(target, fly_ms: float) -> bool:
	if chasers.is_empty():
		return false
	var c: Dictionary = chasers[0]
	chasers.remove_at(0)
	var o = c["obj"]
	if not is_instance_valid(o) or o.dead:
		return false
	c["launched"] = true
	var ps = skill("chaser" + c["elem"])
	var size := int(c["size"])
	o.set_motion(_chaser_motion(c["elem"], 2))
	var info := DnfAttackInfo.from_file(cid, "po/attackinfo/chaser" + c["elem"])
	info.power(0.0, ps.prop(2 + size * 2, 80.0) if ps != null else 80.0)
	info.source = "chaserlaunch"
	o.info = info
	o.max_hits = 1
	o.pierce = false
	var aim: Vector3 = target.pos + Vector3(0, 0, 60) if target != null else o.pos + Vector3(300.0 * facing, 0, -40)
	o.vel = (aim - o.pos) / maxf(0.05, fly_ms / 1000.0)
	o.life_ms = o.t_ms + fly_ms + 400.0
	o.facing = 1 if o.vel.x >= 0.0 else -1   # 物件生成后 vel 是绝对方向
	var me = self
	var elem: String = c["elem"]
	o.on_update_cb = func(obj, _dt):
		if not obj.vars.get("bombed", false) and obj.t_ms >= obj.vars.get("arrive", 0.0) and target != null \
				and is_instance_valid(target) and obj.pos.distance_to(target.pos + Vector3(0, 0, 60)) < 25.0:
			me._chaser_bomb(obj)
	o.vars["arrive"] = o.t_ms + fly_ms * 0.5
	o.on_hit_cb = func(obj, t, _d):
		me._chaser_effect(elem, t)
		me._chaser_bomb(obj)
	return true


func _chaser_bomb(o) -> void:
	if o.vars.get("bombed", false):
		return
	o.vars["bombed"] = true
	o.vel = Vector3.ZERO
	o.set_motion("po/animation/chaserbomb")
	o.life_ms = o.t_ms + o.ani.total_ms()


## 炫纹命中：给自己属性 buff（被动的 buff 数值），冰炫纹按几率减速敌人。
func _chaser_effect(elem: String, target) -> void:
	var ps = skill("chaser" + elem)
	if ps == null:
		return
	match elem:
		"default":
			set_buff("chaser_default", {"move_rate": 1.0 + ps.prop(7, 11.8) / 100.0}, ps.prop(8, 20.0) * 1000.0)
		"fire":
			set_buff("chaser_fire", {"phys_atk_pct": ps.prop(8, 154.0) / STR_PER_PCT,
				"mag_atk_pct": ps.prop(10, 154.0) / STR_PER_PCT}, ps.prop(9, 20.0) * 1000.0)
		"water":
			set_buff("chaser_water", {"stat_physical defense": ps.prop(12, 2311.0)}, ps.prop(13, 20.0) * 1000.0)
			if target != null and world != null and world.roll(ps.prop(7, 67.6)):
				target.apply_status("slow", ps.prop(8, 3.0) * 1000.0, {"move": ps.prop(9, 19.0), "attack": ps.prop(10, 19.0)}, self)
		"dark":
			set_buff("chaser_dark", {"crit_pct": ps.prop(8, 18.9)}, ps.prop(9, 20.0) * 1000.0)
		"light":
			set_buff("chaser_light", {"attack_rate": 1.0 + ps.prop(8, 14.2) / 100.0}, ps.prop(9, 20.0) * 1000.0)


func recent_direct_target():
	if last_direct_target != null and is_instance_valid(last_direct_target) \
			and last_direct_target.state != State.DEAD and now_ms() - last_direct_ms <= LAUNCH_WINDOW_MS:
		return last_direct_target
	return null


# ================================================================== HUD：炫纹数
var _hud_chasers := 0


func step(dt: float) -> void:
	super.step(dt)
	_sync_chaser_hud()


## HUD 增益格显示炫纹数（炫纹发射图标 + 角标，常驻不倒计时；无效果的显示用条目）。
func _sync_chaser_hud() -> void:
	var n := chasers.size()
	if n == _hud_chasers and (n == 0 or status.has_buff("chaserlaunch")):
		return
	_hud_chasers = n
	if n == 0:
		status.remove_buff("chaserlaunch")
		return
	if not status.has_buff("chaserlaunch"):
		status.add_buff("chaserlaunch", 1.0e9, {})
	status.set_buff_stacks("chaserlaunch", n)
