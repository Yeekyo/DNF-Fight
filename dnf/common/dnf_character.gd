class_name DnfCharacter
extends Node2D
## 角色：基础动作状态机 + 2.5D 物理 + 受击反应 + 技能调度。
## 对应原版 chr 的各 [xxx motion]：waiting/move/dash/jump/jumpattack/attack(1..n)/dashattack/
## damage 1/2/down/overturn/sit(起身) 等；数值来自 data/character.json（fair pvp 属性）。
## 职业脚本 res://dnf/<职业>/<职业>.gd 继承本类，覆写普攻/跳攻/跑攻等职业差异。

enum State { STAY, MOVE, DASH, JUMP, JUMP_ATTACK, ATTACK, DASH_ATTACK, SKILL, HIT, AIR, DOWN, GETUP, GRABBED, DEAD }

signal hit_landed(target, info, dmg)
signal damaged(attacker, info, dmg)
signal skill_started(skill)

var cid := ""
var world  # DnfWorld
var team := 0
var level := 60              # 角色等级：低于技能学习等级的技能不加载（觉醒 50 级）；影响防御减伤公式
var stat_scale := 1.0        # HP / MP / 攻击 / 防御倍率（低等级挑战用，见 DNF-Fight/data/config/levels.json）
var display_name := ""       # 界面显示名（死亡之塔 APC 用原版名字；空 = 用职业名）
var cdata := {}
var stats := {}

var pos := Vector3.ZERO      # x 横向 / y 纵深 / z 高度
var vel := Vector3.ZERO      # px/s
var facing := 1
var gravity_scale := 1.0

var hp := 1.0
var hp_max := 1.0
var mp := 0.0
var mp_max := 1.0

var state: int = State.STAY
var state_ms := 0.0
var ani: DnfAni
var ani_rel := ""
var cur_atk: DnfAttackInfo = null
var hit_targets := {}        # 本攻击窗口已命中的目标（instance id）
var auto_reset_hits := true  # 新攻击窗口（前一帧无攻击框）自动清空命中表

var skills := {}             # id -> DnfSkill
var skill_by_key := {}
var cur_skill: DnfSkill = null
var _cmd_skills: Array = []  # 主动技能，按 trigger_priority 降序检测
var _hit_hooks: Array = []   # pre_hit_always 的技能
var last_back_hit_ms := -1e9 # 最近一次被背击的世界时间（逆转反击等）
var inp := DnfInput.new()
var status: DnfStatus        # 异常状态 / buff / 定时回调（dnf_status.gd）

var combo_index := 0
var attack_queued := false
var jump_attack_used := false
var weapon_id := ""            # 生效的武器类型（weapon_type 或职业默认武器，见 character.json weapons / default_weapon）
var weapon_data := {}          # 该武器的原版配置：hit / skill / speed（build_assets.weapon_table）
var weapon_type := ""          # 武器类型（剑魂：sswd / katana / lswd / club / beamswd；由 DnfWorld.add_character 的 opts.weapon 传入）
var hitstun_ms := 0.0
var down_ms := 0.0
var down_hits := 0
var down_protect := false
var air_hits := 0
var bounced := false
var invincible_ms := 0.0
var super_armor_ms := 0.0
var hitstop_ms := 0.0
var grabbed_by: DnfCharacter = null
var grab_targets: Array = []
var _damage_alt := 0
var _land_vz := 0.0

## 被动技能写入的修正：phys_atk_pct / mag_atk_pct / damage_pct / hp_max_add / move_rate / attack_rate / cast_rate / jump_power_pct …
var mods := {}

## 持续类特效（渲染层 scripts/render/buff_fx.gd 只读）：key → spec。spec = {"start": [e…], "loop": [e…], "end": [e…]}，
## e = {"ani": pvf 路径, "back": 画在本体后面, "ground": 贴地（画在所有角色下面，跟随位置）, "dy": 抬高 px, "dx": 前移 px, "args": "%d%d" 替换}。
## 技能在状态开始时 set_buff_fx、结束时 clear_buff_fx；一次性特效（受击闪光等）用 fx_once。
var buff_fx := {}
var fx_events: Array = []      # [{id, e}]，渲染层按 id 增量播放
## 全屏遮罩（渲染层 scripts/render/screen_fx.gd 只读，只影响画面）：key → {"color": [r,g,b], "alpha", "fade_in_ms", "fade_out_ms"}
var screen_dim := {}
## 技能设置的常驻效果层（原版 setEffectLayer，只影响画面）：{"mode": StatusFx.Mode, "color": Color, "alpha": 0~1}，空 = 无。
## 异常状态的效果层优先（冰冻 / 中毒 / 出血等期间显示状态色，结束后恢复）。例：血之狂暴全身变红（frenzy.gd）。
var effect_layer := {}
var fx_seq := 0


# ================================================================== 初始化
const SCALED_STATS := ["HP MAX", "MP MAX", "physical attack", "magical attack", "physical defense", "magical defense"]


func setup(class_id: String, w, team_id: int) -> void:
	cid = class_id
	world = w
	team = team_id
	cdata = DnfData.character(cid)
	# 深拷贝：DnfData 缓存同职业共用一份，技能会直接改 stats（降防、加抗性），不拷贝的话同职业对战时会串到对方
	stats = (cdata.get("fair_pvp_stats", {}) as Dictionary).duplicate(true)
	status = DnfStatus.new(self)
	_load_skills()
	for s in skills.values():
		s.setup()
	for s in skills.values():
		s.apply_passive()
	_hit_hooks = skills.values().filter(func(x): return x.pre_hit_always)
	_apply_weapon()
	for s in skills.values():  # 决斗场开场冷却（skl [pvp] [start cool time]：觉醒 90 秒等）
		var sc = s.data.get("start_cool_ms")
		if sc != null:
			s.cooldown_ms = float(sc)
	hp_max = stat("HP MAX", 40000.0) + float(mods.get("hp_max_add", 0.0))
	mp_max = stat("MP MAX", 20000.0)
	hp = hp_max
	mp = mp_max
	to_state(State.STAY)


func _load_skills() -> void:
	var table := DnfData.skills(cid)
	for k in table:
		var d: Dictionary = table[k]
		var req = d.get("required_level")
		if req != null and int(req) > level:
			continue  # 等级不够，没学会
		var s: DnfSkill = _make_skill(str(d.get("key", "")), d)
		if s == null:
			continue
		s._init_skill(self, d)
		skills[s.id] = s
		skill_by_key[s.key] = s
		if not s.is_passive() and s.get_script() != DnfSkill:  # 没有行为脚本的技能不参与触发
			_cmd_skills.append(s)
	_cmd_skills.sort_custom(func(a, b): return a.trigger_priority() > b.trigger_priority())


## 同一基础职业里已细化的转职：新转职先复用它们的技能脚本（同 key 的技能行为一致，如鬼剑士通用的上挑 / 三段斩）。
const JOB_SIBLINGS := {
	"swordman": ["swordman_weaponmaster"], "fighter": ["fighter_striker"], "gunner": ["gunner_ranger"],
	"mage": ["mage_elementalist"], "priest": ["priest_exorcist"],
}


func _make_skill(key: String, d := {}) -> DnfSkill:
	var paths := ["res://dnf/%s/skills/%s.gd" % [cid, key]]
	for sib in JOB_SIBLINGS.get(String(cdata.get("job", "")), []):
		if sib != cid:
			paths.append("res://dnf/%s/skills/%s.gd" % [sib, key])
	paths.append("res://dnf/common/skills/%s.gd" % key)
	for path in paths:
		if ResourceLoader.exists(path):
			var scr = load(path)
			# 脚本有语法错误时 new() 会报错并返回空，导致 _load_skills 中断、后面的技能全部丢失（快捷栏整片变空）；
			# 改为跳过它、用下一个候选（兄弟职业 / 公共 / 通用实现），只影响这一个技能
			if scr is GDScript and (scr as GDScript).can_instantiate():
				return scr.new()
			push_error("技能脚本无法实例化（语法错误？），改用下一个候选：%s" % path)
	# 通用实现，待细化：主动技能按数据驱动执行（DnfGenericSkill；没有动作数据时播施放动作）
	if String(d.get("type", "")) == "[active]":
		return DnfGenericSkill.new()
	return DnfSkill.new()


# ================================================================== 数据访问
func stat(name: String, default := 0.0) -> float:
	var v := float(stats.get(name, default))
	return v * stat_scale if stat_scale != 1.0 and name in SCALED_STATS else v


func chr_base(name: String, default = 0.0):
	return cdata.get("base", {}).get(name, default)


func motion(name: String, idx := 0) -> String:
	var m: Array = cdata.get("motions", {}).get(name, [])
	return str(m[idx]) if idx < m.size() and m[idx] != null else ""


func motion_count(name: String) -> int:
	return cdata.get("motions", {}).get(name, []).size()


func attack_info_rel(name: String, idx := 0) -> String:
	var m: Array = cdata.get("attack_info", {}).get(name, [])
	return str(m[idx]) if idx < m.size() and m[idx] != null else ""


func skill(key: String) -> DnfSkill:
	return skill_by_key.get(key)


func has_skill(key: String) -> bool:
	return skill_by_key.has(key)


## 武器配置（全职业）：武器类型取 weapon_type（鬼剑士可选），否则职业默认武器。
## 攻速 / 施放速度 = 该类型原版武器 .equ 的 [attack speed] / [cast speed] 众数（‰，+80 = +8%）。
func _apply_weapon() -> void:
	var ws: Dictionary = cdata.get("weapons", {})
	weapon_id = weapon_type if ws.has(weapon_type) else String(cdata.get("default_weapon", ""))
	weapon_data = ws.get(weapon_id, {})
	var sp: Array = weapon_data.get("speed", [])
	if sp.size() >= 2:
		mods["attack_rate"] = float(mods.get("attack_rate", 1.0)) * (1.0 + float(sp[0]) / 1000.0)
		mods["cast_rate"] = float(mods.get("cast_rate", 1.0)) * (1.0 + float(sp[1]) / 1000.0)


## 武器技能系数（chr [weapon skill info]，估：物理 % / 物理固定 / 魔法 % / 魔法固定）：只对本职业技能的伤害生效，
## 普攻 / 跑攻 / 跳攻 / 普通子弹不吃。返回 [百分比部分倍率, 固定部分倍率]。
func weapon_skill_rates(info: DnfAttackInfo) -> Array:
	var k: Array = weapon_data.get("skill", [])
	if k.size() < 4 or info == null or not skill_by_key.has(info.source):
		return [1.0, 1.0]
	return [float(k[2]), float(k[3])] if info.attack_type == "magic" else [float(k[0]), float(k[1])]


## 武器命中修正（chr [weapon hit info]）：只对 [weapon damage apply] 的攻击生效；攻击自身 [hit info] 写了的项优先。
## 第 1 个数值 = 打击停顿 ms（依据：全部 .atk 的分布——连打类 5~15、抓取旋转 0、大招收尾 200~500，与“越重停顿越长”一致；
## 武器 50~120 与 HITSTOP_MS 估值 60 同量级）。第 2 个数值原以为是击退倍率，但大招常见 4~20 且其中不少击退为 0
## （如践踏收尾击退 0、第 2 值 3），不是击退倍率，含义未确认（倾向打击强度 / 震屏），记入 impact、不接物理。
## 没用武器信息的攻击（wda=0）不改停顿，只按自身 [hit info] 给受击特效类型。
## 返回 {type: cut/blow/"", blood: bool, hitstop_ms: -1 = 不改, impact: 第 2 值（未接入）}。
func weapon_hit(info: DnfAttackInfo) -> Dictionary:
	var h: Dictionary = weapon_data.get("hit", {})
	var use_w := info.weapon_damage_apply and not h.is_empty()
	var t := info.hit_info if info.hit_info in ["cut", "blow"] else (String(h.get("type", "")) if use_w else "")
	var blood := info.blood == 1 if info.blood >= 0 else (bool(h.get("blood", false)) if use_w else t == "cut")
	var stop := -1.0
	var impact := -1.0
	if use_w:
		stop = float(h.get("hitstop_ms", -1.0))
		impact = float(h.get("push", -1.0))
		if info.hit_params.size() >= 1 and float(info.hit_params[0]) >= 0.0:
			stop = float(info.hit_params[0])
		if info.hit_params.size() >= 2 and float(info.hit_params[1]) >= 0.0:
			impact = float(info.hit_params[1])
	return {"type": t, "blood": blood, "hitstop_ms": stop * DnfConst.WEAPON_HITSTOP_SCALE if stop >= 0.0 else -1.0, "impact": impact}


## 命中率加成（%，正 = 更准）：武器 [stuck] 取反（DnfConst.WEAPON_STUCK）+ mods.hit_pct（血之狂暴 +、暗天波动眼领域 − 等）
## − 失明 params.hit。公平决斗场基础命中为 0（chr / fairpvpstat 无此字段）。用于 DnfWorld.miss_chance。
func hit_rate() -> float:
	var ws: Array = DnfConst.WEAPON_STUCK.get(weapon_id, [0, 0])
	return -float(ws[0]) + float(mods.get("hit_pct", 0.0)) - status.param("blind", "hit", 0.0)


## 回避率（%）：武器 [stuck resistance]（0.1% 单位）+ mods.evasion_pct。基础为 0。
func evasion_rate() -> float:
	var ws: Array = DnfConst.WEAPON_STUCK.get(weapon_id, [0, 0])
	return float(ws[1]) / 10.0 + float(mods.get("evasion_pct", 0.0))


## 异常状态抗性（原版点数，1000 = 免疫）：mods.status_resist（全部异常状态，暴走等）+ mods.<kind>_resist（单项，如 stun_resist）。
## 由 DnfStatus.apply 使用（见该文件头）。
func status_resist(kind: String) -> float:
	return float(mods.get("status_resist", 0.0)) + float(mods.get(kind + "_resist", 0.0))


## 攻击力加成（%）：mods.phys_atk_pct / mag_atk_pct + 力量 / 智力点数（mods.str / mods.int）按 DnfConst.stat_pct 换算。
func atk_pct(magic: bool) -> float:
	return float(mods.get("mag_atk_pct" if magic else "phys_atk_pct", 0.0)) \
		+ DnfConst.stat_pct(float(mods.get("int" if magic else "str", 0.0)))


## 速率：USE_STAT_SPEED=false 时恒为 1，只叠加被动修正。
func rate(kind: String) -> float:
	var r := 1.0
	match kind:
		"attack":
			if DnfConst.USE_STAT_SPEED:
				r = stat("attack speed", 10000.0) / 10000.0
			r *= float(mods.get("attack_rate", 1.0))
		"cast":
			if DnfConst.USE_STAT_SPEED:
				r = stat("cast speed", 10000.0) / 10000.0
			r *= float(mods.get("cast_rate", 1.0))
		"move":
			if DnfConst.USE_STAT_SPEED:
				r = stat("move speed", 10000.0) / 10000.0
			r *= float(mods.get("move_rate", 1.0))
	return r


func weight_factor(info: DnfAttackInfo) -> float:
	if info.ignore_weight:
		return 1.0
	return clampf(DnfConst.STD_WEIGHT / maxf(1.0, stat("weight", DnfConst.STD_WEIGHT)), 0.75, 1.35)


# ================================================================== 动画 / 攻击信息
func play_ani(rel: String, speed_kind := "attack") -> DnfAni:
	var d := DnfData.ani(cid, rel)
	ani = DnfAni.new(d, rel)
	ani.weapon = weapon_type
	ani_rel = rel
	ani.speed = rate(speed_kind) if speed_kind != "none" else 1.0
	hit_targets.clear()
	if ani.is_valid():
		_on_frame(0)
	return ani


func play_motion(name: String, idx := 0, speed_kind := "none", force_loop := false) -> DnfAni:
	var a := play_ani(motion(name, idx), speed_kind)
	if force_loop:
		a.loop = true
	return a


func set_attack(rel: String) -> DnfAttackInfo:
	cur_atk = DnfAttackInfo.from_file(cid, rel)
	hit_targets.clear()
	return cur_atk


func reset_hits() -> void:
	hit_targets.clear()


func _on_frame(i: int) -> void:
	if auto_reset_hits and i > 0 and ani.atk_window_started():
		hit_targets.clear()
	if state == State.SKILL and cur_skill != null:
		cur_skill.on_frame(i, ani.frames[i])


func _on_ani_end() -> void:
	match state:
		State.SKILL:
			if cur_skill != null:
				cur_skill.on_ani_end()
		State.ATTACK:
			if attack_queued and combo_index + 1 < motion_count("attack"):
				start_attack(combo_index + 1)
			else:
				to_state(State.STAY)
		State.DASH_ATTACK:
			to_state(State.STAY)
		State.JUMP_ATTACK:
			_resume_jump_fall()
		State.GETUP:
			to_state(State.STAY)


# ================================================================== 状态切换
func to_state(st: int) -> void:
	state = st
	state_ms = 0.0
	match st:
		State.STAY:
			vel = Vector3(0, 0, vel.z if pos.z > 0 else 0.0)
			cur_atk = null
			combo_index = 0
			attack_queued = false
			air_hits = 0
			down_hits = 0
			down_protect = false
			bounced = false
			gravity_scale = 1.0
			play_motion("waiting", 0, "none", true)
			if world:
				world.on_recovered(self)
		State.MOVE:
			play_motion("move", 0, "move", true)
		State.DASH:
			play_motion("dash", 0, "move", true)
		State.DEAD:
			cur_atk = null


func is_airborne() -> bool:
	return pos.z > 0.5 or vel.z > 0.0


func is_grounded() -> bool:
	return not is_airborne()


func is_controllable() -> bool:
	return state in [State.STAY, State.MOVE, State.DASH]


func is_super_armor() -> bool:
	return super_armor_ms > 0.0 or (ani != null and ani.damage_type() == DnfConst.DamageType.SUPER_ARMOR) \
		or bool(mods.get("super_armor", false))


func is_invincible() -> bool:
	return invincible_ms > 0.0 or state == State.DEAD or down_protect \
		or (ani != null and ani.damage_type() == DnfConst.DamageType.UNBREAKABLE)


# ================================================================== 每逻辑帧
func step(dt: float) -> void:
	inp.tick(dt)
	status.tick(dt)
	for s in skills.values():
		s.tick_cooldown(dt)
	mp = minf(mp_max, mp + stat("MP regen speed", 0.0) / 100.0 * dt / 1000.0)  # 估：回蓝换算
	invincible_ms = maxf(0.0, invincible_ms - dt)
	super_armor_ms = maxf(0.0, super_armor_ms - dt)
	if hitstop_ms > 0.0:
		hitstop_ms -= dt
		return
	state_ms += dt
	_update_state(dt)
	if state != State.SKILL:
		for s in skills.values():
			s.on_owner_state(state, dt)
	if ani != null:
		for i in ani.advance(dt):
			_on_frame(i)
		if ani.finished and not ani.end_fired:
			ani.end_fired = true  # 每段动画只触发一次结束事件（set_frame 重播会复位）
			_on_ani_end()
	# 起身兜底：部分怪物（精灵、玩具兵等）没有可用的起身动画（缺 sit / down 无第二保持帧 / sit 是循环动画），
	# 动画永远播不完会一直卡在无敌的 GETUP；超过 GETUP_FALLBACK_MS 直接站起（估）
	if state == State.GETUP and (ani == null or not ani.is_valid() or ani.loop) and state_ms >= DnfConst.GETUP_FALLBACK_MS:
		to_state(State.STAY)
	_integrate(dt)
	position = Vector2(pos.x, pos.y - pos.z)


func _update_state(dt: float) -> void:
	if status.locked() and is_controllable():
		on_locked("", 0.0)  # 倒地起身 / 落地后仍在眩晕、冰冻中：重新进入硬直
	match state:
		State.STAY, State.MOVE:
			_ground_control()
		State.DASH:
			_dash_control()
		State.JUMP:
			_jump_control()
		State.JUMP_ATTACK:
			_try_skills()
		State.ATTACK:
			_attack_control()
		State.DASH_ATTACK:
			_try_skills()
		State.SKILL:
			if cur_skill != null:
				cur_skill.t_ms += dt
				cur_skill.on_update(dt)
				if state == State.SKILL and cur_skill != null and cur_skill.cancelable_by_skill:
					_try_skills()
		State.HIT:
			hitstun_ms -= dt
			if status.locked():
				hitstun_ms = maxf(hitstun_ms, 1.0)
			elif not _try_skills() and hitstun_ms <= 0.0:
				to_state(State.STAY)
		State.AIR:
			_try_skills()
		State.DOWN:
			down_ms -= dt
			if not _try_skills() and down_ms <= 0.0:
				get_up()
		State.GRABBED:
			if grabbed_by == null or grabbed_by.state != State.SKILL or state_ms > DnfConst.GRAB_ESCAPE_MS:
				release_from_grab()


# ---- 地面
func _ground_control() -> void:
	if _try_skills():
		return
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		start_attack(0)
		return
	if inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		start_jump(false)
		return
	var ax := inp.axis_x()
	var ay := inp.axis_y()
	if ax != 0 and inp.double_tapped(DnfInput.Key.RIGHT if ax > 0 else DnfInput.Key.LEFT):
		facing = ax
		to_state(State.DASH)
		return
	if ax != 0 or ay != 0:
		if ax != 0:
			facing = ax
		vel.x = ax * DnfConst.WALK_X * rate("move")
		vel.y = ay * DnfConst.WALK_Y * rate("move")
		if state != State.MOVE:
			to_state(State.MOVE)
	else:
		vel.x = 0.0
		vel.y = 0.0
		if state != State.STAY:
			to_state(State.STAY)


func _dash_control() -> void:
	if _try_skills():
		return
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		start_dash_attack()
		return
	if inp.pressed(DnfInput.Key.JUMP):
		inp.consume(DnfInput.Key.JUMP)
		start_jump(true)
		return
	if inp.axis_x() != facing:
		to_state(State.STAY)
		return
	vel.x = facing * DnfConst.WALK_X * DnfConst.DASH_MULT * rate("move")
	vel.y = inp.axis_y() * DnfConst.WALK_Y * rate("move")


# ---- 普攻（原版：X 连按依次 attack motion 1..n，attack info 对应）
func start_attack(i: int) -> void:
	state = State.ATTACK
	state_ms = 0.0
	combo_index = i
	attack_queued = false
	var ax := inp.axis_x()
	if ax != 0:
		facing = ax
	vel.x = 0.0
	vel.y = 0.0
	play_ani(motion("attack", i), "attack")
	_set_basic_attack(attack_info_rel("attack", i), "attack%d" % (i + 1))


func _set_basic_attack(rel: String, source: String) -> void:
	if rel == "":
		cur_atk = null
		return
	set_attack(rel)
	cur_atk.source = source
	cur_atk.power_pct = (100.0 + cur_atk.damage_bonus) * (1.0 + float(mods.get("basic_attack_pct", 0.0)) / 100.0)


func _attack_control() -> void:
	if _try_skills():
		return
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		attack_queued = true
	if attack_queued and combo_index + 1 < motion_count("attack") and ani.progress() >= DnfConst.ATTACK_CHAIN_RATIO:
		start_attack(combo_index + 1)


func start_dash_attack() -> void:
	state = State.DASH_ATTACK
	state_ms = 0.0
	play_ani(motion("dashattack"), "attack")
	_set_basic_attack(attack_info_rel("dashattack"), "dashattack")
	vel.x = facing * DnfConst.WALK_X * DnfConst.DASH_MULT * 0.6


# ---- 跳跃（jump.ani 里有两个超长延迟帧：上升保持帧 / 下落保持帧，由程序按竖直速度切换）
func start_jump(from_dash: bool) -> void:
	state = State.JUMP
	state_ms = 0.0
	jump_attack_used = false
	var power := stat("jump power", 4300.0) / 10.0 * (1.0 + float(mods.get("jump_power_pct", 0.0)) / 100.0)
	vel.z = power * DnfConst.JUMP_VZ_PER_POWER
	var jx := stat("jump speed", 950.0) / 10.0 * DnfConst.JUMP_X_PER_SPEED
	if from_dash:
		jx *= DnfConst.JUMP_DASH_X_MULT
	var ax := inp.axis_x()
	if ax != 0:
		facing = ax
	vel.x = ax * jx
	vel.y = inp.axis_y() * DnfConst.WALK_Y * 0.5
	pos.z = maxf(pos.z, 0.01)
	play_motion("jump", 0, "none")


func _jump_control() -> void:
	if _try_skills():
		return
	if not jump_attack_used and inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		start_jump_attack()
		return
	var h1 := ani.find_hold_frame(0)
	if h1 >= 0 and vel.z <= 0.0 and ani.index <= h1:
		ani.set_frame(h1 + 1)


func start_jump_attack() -> void:
	state = State.JUMP_ATTACK
	state_ms = 0.0
	jump_attack_used = true
	play_ani(motion("jumpattack"), "attack")
	_set_basic_attack(attack_info_rel("jumpattack"), "jumpattack")


func _resume_jump_fall() -> void:
	state = State.JUMP
	cur_atk = null
	play_motion("jump", 0, "none")
	var h1 := ani.find_hold_frame(0)
	var h2 := ani.find_hold_frame(h1 + 1) if h1 >= 0 else -1
	if h2 >= 0:
		ani.set_frame(h2)


# ---- 倒地 / 起身
## 原版 down.ani = 被击倒腾空(…保持帧①) → 躺地(保持帧②) → 起身(其余帧)。
func _down_holds() -> Vector2i:
	var d := DnfAni.new(DnfData.ani(cid, motion("down")))
	var h1 := d.find_hold_frame(0)
	var h2 := d.find_hold_frame(h1 + 1) if h1 >= 0 else -1
	return Vector2i(h1, h2)


func play_air_motion() -> void:
	play_motion("down", 0, "none")


func get_up() -> void:
	state = State.GETUP
	state_ms = 0.0
	down_protect = false
	vel = Vector3.ZERO
	var h := _down_holds()
	var a: DnfAni
	if h.y >= 0 and h.y + 1 < DnfAni.new(DnfData.ani(cid, motion("down"))).frame_count():
		a = play_motion("down", 0, "none")
		a.set_frame(h.y + 1)
	else:
		a = play_motion("sit", 0, "none")
	invincible_ms = maxf(invincible_ms, DnfConst.GETUP_INVINCIBLE_MS + a.total_ms() - a.elapsed_ms())


func _enter_down() -> void:
	state = State.DOWN
	state_ms = 0.0
	down_ms = DnfConst.DOWN_MS
	vel = Vector3(vel.x * 0.3, 0, 0)
	pos.z = 0.0
	var a := play_motion("down", 0, "none")
	var h := _down_holds()
	if h.y >= 0:
		a.set_frame(h.y)


# ================================================================== 物理
func _integrate(dt: float) -> void:
	if state == State.GRABBED:
		return
	var s := dt / 1000.0
	var old := pos
	pos.x += vel.x * s
	pos.y += vel.y * s
	if pos.z > 0.0 or vel.z > 0.0:
		vel.z -= DnfConst.GRAVITY * gravity_scale * s
		pos.z += vel.z * s
		if pos.z <= 0.0:
			pos.z = 0.0
			_land_vz = -vel.z
			vel.z = 0.0
			_on_land()
	if pos.z <= 0.0 and state in [State.HIT, State.DOWN, State.GETUP, State.DASH_ATTACK]:
		vel.x = move_toward(vel.x, 0.0, DnfConst.GROUND_FRICTION * s)
		vel.y = move_toward(vel.y, 0.0, DnfConst.GROUND_FRICTION * s)
	if world:
		var r: Rect2 = world.stage_rect
		pos.x = clampf(pos.x, r.position.x, r.end.x)
		pos.y = clampf(pos.y, r.position.y, r.end.y)
		# 原版地图的可走网格：走进不可走的格子时分轴退回（贴墙滑动）
		if world.map != null and not world.map.walkable(pos.x, pos.y):
			if world.map.walkable(old.x, pos.y):
				pos.x = old.x
			elif world.map.walkable(pos.x, old.y):
				pos.y = old.y
			else:
				pos.x = old.x
				pos.y = old.y


func _on_land() -> void:
	match state:
		State.JUMP, State.JUMP_ATTACK:
			to_state(State.STAY)
		State.SKILL:
			if cur_skill != null:
				cur_skill.on_landed()
		State.AIR:
			if not bounced and _land_vz > DnfConst.BOUNCE_MIN_VZ:
				bounced = true
				vel.z = _land_vz * DnfConst.BOUNCE_KEEP
				pos.z = 0.01
			else:
				_enter_down()
		State.HIT:
			to_state(State.STAY)


# ================================================================== 技能
func _try_skills() -> bool:
	while not inp.slot_queue.is_empty():
		var s: DnfSkill = skills.get(int(inp.slot_queue.pop_front()))
		if s != null and s.can_use():
			start_skill(s)
			return true
	for s in _cmd_skills:
		if s.can_use() and s.want_trigger(inp):
			start_skill(s)
			return true
	return false


## 直接释放（AI/测试用，同样检查 can_use）。
func cast(key_or_id, force := false) -> bool:
	var s: DnfSkill = skills.get(key_or_id) if key_or_id is int else skill_by_key.get(key_or_id)
	if s == null or (not force and not s.can_use()):
		return false
	start_skill(s)
	return true


func start_skill(s: DnfSkill) -> void:
	if cur_skill != null and cur_skill != s:
		end_skill(cur_skill, true)
	mp = maxf(0.0, mp - s.mp_cost())
	cur_skill = s
	s.active = true
	s.t_ms = 0.0
	s.phase = 0
	s.vars = {}
	state = State.SKILL
	state_ms = 0.0
	cur_atk = null
	hit_targets.clear()
	auto_reset_hits = true
	if s.turn_on_start and inp.axis_x() != 0:
		facing = inp.axis_x()
	s.start_cooldown()
	skill_started.emit(s)
	s.on_start()


func end_skill(s: DnfSkill, interrupted: bool) -> void:
	if cur_skill != s:
		return
	s.active = false
	cur_skill = null
	cur_atk = null
	auto_reset_hits = true
	for t in grab_targets.duplicate():
		release_target(t)
	s.on_end(interrupted)
	if interrupted or state != State.SKILL:
		return
	if is_airborne():
		state = State.JUMP
		jump_attack_used = true
		play_motion("jump", 0, "none")
		var h1 := ani.find_hold_frame(0)
		var h2 := ani.find_hold_frame(h1 + 1) if h1 >= 0 else -1
		if h2 >= 0:
			ani.set_frame(h2)
	else:
		to_state(State.STAY)


## 切换到同一技能的下一段（不重新扣 MP/冷却）。
func skill_goto(rel_ani: String, atk_rel := "", speed_kind := "attack") -> void:
	play_ani(rel_ani, speed_kind)
	if atk_rel != "":
		set_attack(atk_rel)


## 投射物攻击框（和画面）按比例缩放（技能“大小比率”）。
func scale_object_boxes(p: DnfPassiveObject, sx: float, sy := -1.0, sz := -1.0) -> void:
	if p != null:
		p.scale_boxes(sx, sy, sz)


## 只保留 ani 的某一帧并设成保持帧（原版由程序控制的姿势，如银光落刃下刺、空中姿势）。
func play_hold_frame(rel: String, frame_idx: int, hold_ms := 100000.0) -> DnfAni:
	var d: Dictionary = DnfData.ani(cid, rel).duplicate(true)
	var frames: Array = d.get("frames", [])
	if frames.is_empty():
		return play_ani(rel)
	var f: Dictionary = frames[clampi(frame_idx, 0, frames.size() - 1)]
	f["delay"] = hold_ms
	d["frames"] = [f]
	d["loop"] = 0
	ani = DnfAni.new(d, rel)
	ani.weapon = weapon_type
	ani_rel = rel
	hit_targets.clear()
	return ani


func spawn_object(obj_rel: String, offset := Vector3.ZERO, params := {}) -> DnfPassiveObject:
	var p := DnfPassiveObject.new()
	p.setup(self, obj_rel, pos + Vector3(offset.x * facing, offset.y, offset.z), facing, params)
	if cur_skill != null:
		p.skill = cur_skill
	if world:
		world.add_object(p)
		var sf: Dictionary = params.get("spawn_fx", {})
		if not sf.is_empty():   # 生成特效（枪口火光等）：在生成点播放一次；offset（相对朝向）= 画面锚点，可与判定用的生成点不同
			var at: Vector3 = p.pos
			if sf.has("offset"):
				var o: Vector3 = sf["offset"]
				at = pos + Vector3(o.x * facing, o.y, o.z)
			world.play_fx(String(sf.get("ani", "")), at, facing, sf)
	return p


# ================================================================== 程序判定（不依赖 ani 攻击框窗口）
## 即时范围判定：local_box 为相对自身、朝右的 [x,y,z,w,d,h]。返回命中数。max_targets>0 时只打最近的几个。
func area_hit(local_box: Array, info: DnfAttackInfo, max_targets := 0) -> int:
	if world == null or info == null:
		return 0
	var wb := DnfBox.list_to_world([local_box], pos, facing)
	var cands: Array = []
	for t in world.enemies_of(self):
		if world.can_hit(self, t, info) and DnfBox.any_overlap(wb, t.world_dmg_boxes()):
			cands.append(t)
	cands.sort_custom(func(a, b): return absf(a.pos.x - pos.x) < absf(b.pos.x - pos.x))
	var n := 0
	var tried := 0
	for t in cands:
		if max_targets > 0 and tried >= max_targets:
			break
		tried += 1
		if world.roll_miss(self, t, info):   # MISS：不结算、不触发命中回调、不计入返回的命中数，但占用目标名额
			continue
		var dmg: int = world.apply_hit(self, t, info)
		on_attack_hit(t, info, dmg)
		n += 1
	return n


## 当前 ani 帧的攻击框是否碰到 target 的受击框（不需要 cur_atk，投技抓取判定用）。
func atk_touches(target) -> bool:
	if ani == null or not ani.has_atk():
		return false
	return DnfBox.any_overlap(DnfBox.list_to_world(ani.atk_boxes(), pos, facing), target.world_dmg_boxes())


## 当前攻击框碰到的第一个可抓取敌人（只判框，不结算）。
func find_grab_target():
	if world == null:
		return null
	for t in world.enemies_of(self):
		if t.can_be_grabbed() and atk_touches(t):
			return t
	return null


# ================================================================== 抓取（投技）
func can_be_grabbed() -> bool:
	return state not in [State.AIR, State.DOWN, State.GETUP, State.GRABBED, State.DEAD] and not is_invincible() \
		and pos.z < 1.0


func grab(target: DnfCharacter) -> bool:
	if target == null or not target.can_be_grabbed():
		return false
	if target.cur_skill != null:
		target.end_skill(target.cur_skill, true)
	target.state = State.GRABBED
	target.state_ms = 0.0
	target.grabbed_by = self
	target.vel = Vector3.ZERO
	target.cur_atk = null
	target.play_motion("damage_1", 0, "none")
	grab_targets.append(target)
	return true


## 把被抓目标放到相对自己的位置（offset.x 按朝向镜像）。
func hold_target(target: DnfCharacter, offset: Vector3) -> void:
	target.pos = pos + Vector3(offset.x * facing, offset.y, offset.z)
	if world:  # 被抓期间不走 _integrate 的场地夹取：在这里夹住，否则放开时会一帧弹回场内（像闪现）
		var r: Rect2 = world.stage_rect
		target.pos.x = clampf(target.pos.x, r.position.x, r.end.x)
		target.pos.y = clampf(target.pos.y, r.position.y, r.end.y)
	target.position = Vector2(target.pos.x, target.pos.y - target.pos.z)


## 放开目标；给 info 则以一次命中结算（投掷落地伤害等）。
func release_target(target: DnfCharacter, info: DnfAttackInfo = null) -> void:
	grab_targets.erase(target)
	if target.grabbed_by != self:
		return
	target.grabbed_by = null
	if target.state == State.GRABBED:   # 先解除抓取，否则 take_hit 会把最后一击当成“被抓中”而不做击倒 / 击飞
		target.release_from_grab()
	if info != null and world:
		world.apply_hit(self, target, info)


func release_from_grab() -> void:
	if grabbed_by != null:
		grabbed_by.grab_targets.erase(self)
	grabbed_by = null
	if pos.z > 0.5:
		state = State.AIR
		play_air_motion()
	else:
		to_state(State.STAY)


# ================================================================== 受击
func now_ms() -> float:
	return world.now_ms if world else 0.0


## 受击前（伤害已算好、尚未扣血）：记录背击，交给当前技能和常驻钩子处理格挡 / 减伤。
func pre_take_hit(hit: Dictionary) -> void:
	if hit["back"]:
		last_back_hit_ms = now_ms()
	if cur_skill != null:
		cur_skill.on_owner_pre_hit(hit)
	for s in _hit_hooks:
		if s != cur_skill and not hit["blocked"]:
			s.on_owner_pre_hit(hit)


## 由 DnfWorld 在命中时调用（伤害已计算）。
func take_hit(attacker, info: DnfAttackInfo, dmg: int) -> void:
	hp = maxf(0.0, hp - dmg)
	hitstop_ms = maxf(hitstop_ms, info.hitstop_ms + info.stuck_ms)
	damaged.emit(attacker, info, dmg)
	if state == State.GRABBED and not info.is_grab:
		return
	if info.reaction == "none" and not info.is_grab:
		if hp <= 0.0:
			_die()
		return
	if is_super_armor() and not info.ignore_super_armor and not info.is_grab:
		# 霸体受击：原版通用红光 common/commoneffect/animation/superarmordamage（图本身已在胸口高度）
		fx_once({"ani": "common/commoneffect/animation/superarmordamage.ani"})
		return
	if cur_skill != null:
		end_skill(cur_skill, true)
	var src_x: float = attacker.pos.x if attacker != null else pos.x
	var dir := signf(pos.x - src_x)
	if dir == 0.0:
		dir = float(attacker.facing) if attacker != null else -float(facing)
	facing = -int(dir)
	var wf := weight_factor(info)
	vel.x = dir * info.push_aside * DnfConst.PUSH_SCALE * wf
	var lift := info.lift_up * DnfConst.LIFT_SCALE * wf
	if state in [State.DOWN, State.GETUP]:
		down_hits += 1
		if down_hits >= DnfConst.DOWN_HIT_LIMIT:
			down_protect = true
		if lift > 0.0:
			state = State.AIR
			state_ms = 0.0
			bounced = true
			vel.z = lift * 0.5
			pos.z = maxf(pos.z, 0.01)
			play_motion("down", 0, "none")
	elif is_airborne() or state == State.AIR:
		air_hits += 1
		gravity_scale = 1.0 + DnfConst.AIR_GRAVITY_GROWTH * air_hits
		vel.z = maxf(lift, 60.0)
		state = State.AIR
		state_ms = 0.0
		play_air_motion()
	elif info.launches_ground_target() and lift > 0.0:
		air_hits = 1
		gravity_scale = 1.0 + DnfConst.AIR_GRAVITY_GROWTH
		vel.z = lift
		pos.z = 0.01
		state = State.AIR
		state_ms = 0.0
		bounced = false
		play_air_motion()
	else:
		state = State.HIT
		state_ms = 0.0
		var hr := stat("hit recovery", 10000.0) / 10.0
		hitstun_ms = info.force_hit_stun_ms if info.force_hit_stun_ms >= 0.0 else DnfConst.HITSTUN_BASE_MS * 1000.0 / maxf(100.0, hr)
		_damage_alt = 1 - _damage_alt
		play_motion("damage_%d" % (_damage_alt + 1), 0, "none")
	if hp <= 0.0:
		_die()
	elif dmg > 0:
		status.on_hit_taken()


# ================================================================== 异常状态
func apply_status(kind: String, ms: float, params := {}, src = null) -> bool:
	return status.apply(kind, ms, params, src)


## 眩晕 / 冰冻 / 束缚开始（由 DnfStatus 调用）：打断技能，进入受击硬直直到状态结束；冰冻时动作定格。
## 空中、倒地、被抓时只记录状态，落地 / 起身后再锁。
func on_locked(kind: String, ms: float) -> void:
	if is_airborne() or state in [State.AIR, State.DOWN, State.GETUP, State.GRABBED, State.DEAD]:
		return
	if cur_skill != null:
		end_skill(cur_skill, true)
	if state != State.HIT:
		state = State.HIT
		state_ms = 0.0
		play_motion("damage_1", 0, "none")
	vel.x = 0.0
	vel.y = 0.0
	cur_atk = null
	hitstun_ms = maxf(hitstun_ms, ms)
	if ani != null and (kind == "freeze" or status.has("freeze")):
		ani.paused = true


func on_unlocked(_kind: String) -> void:
	if ani != null:
		ani.paused = false
	if state == State.HIT:
		hitstun_ms = minf(hitstun_ms, 0.0)


## 持续伤害 / 感电追加伤害：只扣血，不触发受击动作，不计入连击。
func take_dot(kind: String, dmg: int, src = null) -> void:
	if dmg <= 0 or state == State.DEAD or hp <= 0.0:
		return
	var info := DnfAttackInfo.new()
	info.reaction = "none"
	info.source = kind
	hp = maxf(0.0, hp - dmg)
	damaged.emit(src, info, dmg)
	if hp <= 0.0:
		_die()


func _die() -> void:
	if cur_skill != null:
		end_skill(cur_skill, true)
	if is_airborne():
		state = State.AIR
	else:
		_enter_down()
	down_ms = 1e9


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	hit_landed.emit(target, info, dmg)
	var s: DnfSkill = from_object.skill if from_object != null else cur_skill
	if s != null and (from_object != null or info.source == s.key or info == cur_atk):
		s.on_hit(target, info, dmg)
		_auto_shake(s)


const SHAKE_MAX_MS := 2000.0
## 原版 skl [shake screen]（强度, 毫秒）：每次施放首次命中时震屏（时机估：原版由程序决定，取首次命中）。只影响画面。
func _auto_shake(s: DnfSkill) -> void:
	if not s.auto_shake or world == null or s.vars.get("_shaken", false):
		return
	var sh = s.data.get("shake_screen")
	if sh is Array and sh.size() >= 2:
		s.vars["_shaken"] = true
		# 上限 2 秒（估）：59 个技能中 56 个在 100~800ms，怒气爆发 [2, 10000] 明显异常（疑为原版数据笔误）
		world.request_shake(float(sh[0]), minf(float(sh[1]), SHAKE_MAX_MS))


# ================================================================== 判定框
func world_atk_boxes() -> Array:
	if cur_atk == null or ani == null or not ani.has_atk():
		return []
	return DnfBox.list_to_world(ani.atk_boxes(), pos, facing)


func world_dmg_boxes() -> Array:
	var boxes: Array = ani.dmg_boxes() if ani != null else []
	if boxes.is_empty():
		var w: Array = chr_base("width", [40, 10])
		if state in [State.DOWN, State.GETUP]:
			boxes = [[-50, -5, 0, 100, 10, 25]]
		else:
			boxes = [[-int(w[0]) / 2, -5, 0, int(w[0]), 10, 95]]
	return DnfBox.list_to_world(boxes, pos, facing)


func state_name() -> String:
	return State.keys()[state]


# ------------------------------------------------------------------ 持续类特效（渲染用标记）
func set_buff_fx(key: String, spec: Dictionary) -> void:
	buff_fx[key] = spec


func clear_buff_fx(key: String) -> void:
	buff_fx.erase(key)


## 一次性特效：e 同 buff_fx 的条目；跟随本体播放一遍。
func fx_once(e: Dictionary) -> void:
	fx_seq += 1
	fx_events.append({"id": fx_seq, "e": e})
	if fx_events.size() > 16:
		fx_events.pop_front()
