extends "res://dnf/priest_exorcist/priest_exorcist.gd"
## 复仇者（圣职者 growtype 4，武器镰刀 scythe，觉醒：末日审判者 / 魔化：末日审判者）职业脚本。
## 继承驱魔师脚本；圣职者通用技能（空斩打、虎袭、落凤锤、直拳冲击、勾拳追击、恶魔之手、武器祝福等）复用驱魔师脚本（JOB_SIBLINGS）。
## 复仇者专属（skills/ 下，共用 avenger_skill.gd）：
##   恶魔之力（被动 devilstrike）：
##     - 普攻换成 avengerattack1~3 + avengerattack4_scythe（攻击信息 avengerattack1~4）；
##     - 恶魔能量：普攻 / 技能命中时积攒（上限 prop(0)=150），头顶显示原版能量条 devilstrike/gauge（估：只显示三档）；
##     - 施放技能后按 Z / X / C 追加恶魔影子攻击（devilstrike1 / 2 / 3.obj），消耗能量；连续按 X 依次施放三种。
##       普攻、恶魔形态、黑暗之触中不能追加。实现见 skills/devilstrike.gd。
##   镰刀精通（被动 scythemastery）：普攻变为魔法攻击，魔攻 / 攻速 / 暗抗加成、光抗减少（skills/scythemastery.gd）。
##   魔化：末日审判者（觉醒 awakening）：恶魔形态期间身体动作换成 animation/avengerawakening/*，
##     普攻 / 跑攻换成恶魔攻击，Z / C / ←→ + Z 是恶魔护盾 / 恶魔之爪 / 审判，其它技能不能用（skills/awakening.gd）。

const AV_ATTACK_ANIS := ["animation/avengerattack1", "animation/avengerattack2", "animation/avengerattack3",
	"animation/avengerattack4_scythe"]
const DEMON_MOTIONS := {"waiting": "animation/avengerawakening/stay", "rest": "animation/avengerawakening/stay",
	"simple_rest": "animation/avengerawakening/stay", "move": "animation/avengerawakening/move",
	"simple_move": "animation/avengerawakening/move", "dash": "animation/avengerawakening/dash",
	"dashattack": "animation/avengerawakening/dashattack", "sit": "animation/avengerawakening/sit",
	"getitem": "animation/avengerawakening/getitem"}
const DEVIL_SKILL_GAIN_MAX := 15.0   # 估：一次技能最多积攒的能量

var devil := 0.0                 # 恶魔能量
var demon = null                 # 恶魔形态中 = 觉醒技能对象（skills/awakening.gd）
var _skill_gain := 0.0


func setup(class_id: String, w, team_id: int) -> void:
	super.setup(class_id, w, team_id)
	hit_landed.connect(_on_av_hit)
	skill_started.connect(func(_s): _skill_gain = 0.0)


func stat(name: String, default := 0.0) -> float:
	var add: Dictionary = mods.get("stat_add", {})
	return super.stat(name, default) + float(add.get(name, 0.0))


func add_stat(name: String, v: float) -> void:
	var add: Dictionary = mods.get("stat_add", {})
	add[name] = float(add.get(name, 0.0)) + v
	mods["stat_add"] = add


# ================================================================== 普攻（恶魔之力 / 恶魔形态）
func motion(name: String, idx := 0) -> String:
	if demon != null:
		if name == "attack":
			return "animation/avengerawakening/attack%d" % (mini(idx, 2) + 1)
		if DEMON_MOTIONS.has(name):
			return DEMON_MOTIONS[name]
	elif name == "attack" and has_skill("devilstrike") and idx < AV_ATTACK_ANIS.size():
		return AV_ATTACK_ANIS[idx]
	return super.motion(name, idx)


func motion_count(name: String) -> int:
	if demon != null and name == "attack":
		return 3
	return super.motion_count(name)


func attack_info_rel(name: String, idx := 0) -> String:
	if demon != null:
		if name == "attack":
			return "attackinfo/awakeningattack%d" % (mini(idx, 2) + 1)
		if name == "dashattack":
			return "attackinfo/awakeningdashattack"
	elif name == "attack" and has_skill("devilstrike"):
		return "attackinfo/avengerattack%d" % (mini(idx, 3) + 1)
	return super.attack_info_rel(name, idx)


func _set_basic_attack(rel: String, source: String) -> void:
	super._set_basic_attack(rel, source)
	if cur_atk == null:
		return
	if demon != null:
		cur_atk.power(demon.basic_pct(source))
		cur_atk.attack_type = "magic"
		cur_atk.element = "dark"
	elif has_skill("scythemastery"):
		cur_atk.attack_type = "magic"   # 镰刀精通：基本攻击类型变成魔法攻击


# ================================================================== 恶魔形态：只能用三招，C 不能跳
func _try_skills() -> bool:
	if demon != null:
		return demon.try_demon_skill()
	return super._try_skills()


func start_jump(from_dash: bool) -> void:
	if demon != null:
		return
	super.start_jump(from_dash)


func pre_take_hit(hit: Dictionary) -> void:
	super.pre_take_hit(hit)
	if demon != null:
		demon.absorb_hit(hit)


# ================================================================== 恶魔之力：技能进行中按 Z / X / C 追加
func _update_state(dt: float) -> void:
	if demon == null and state == State.SKILL:
		var ds = skill("devilstrike")
		if ds != null and ds.has_method("try_follow"):
			ds.try_follow()   # 恶魔影子单独攻击，不打断当前技能
	super._update_state(dt)


# ================================================================== 恶魔能量
func devil_max() -> float:
	var ds = skill("devilstrike")
	return ds.prop(0, 150.0) if ds != null else 0.0


func add_devil(n: float) -> void:
	if devil_max() <= 0.0:
		return
	var nm = skill("nightmare")
	if nm != null and n > 0.0:
		n += nm.prop(0, 1.0)   # 恶魔唤醒：恶魔能量增加值
	devil = clampf(devil + n, 0.0, devil_max())
	_show_gauge()


func spend_devil(n: float) -> bool:
	if devil + 0.001 < n:
		return false
	devil -= n
	_show_gauge()
	return true


## 头顶能量条（原版 devilstrike/gauge 小图标；估：只分“有 / 够追加 / 满”三档显示）。
func _show_gauge() -> void:
	const G := "character/priest/effect/animation/devilstrike/gauge/"
	if devil <= 0.0:
		clear_buff_fx("devil_gauge")
		return
	var top := "5_gauge_normal_max" if devil >= devil_max() else ("5_gauge_normal_bar" if devil >= 20.0 else "4_gaugebar_normal_flash")
	set_buff_fx("devil_gauge", {"loop": [{"ani": G + "4_gaugebar_normal_base.ani", "dy": 150.0},
		{"ani": G + top + ".ani", "dy": 150.0}]})


func _on_av_hit(_target, info, _dmg) -> void:
	if info == null or demon != null:
		return
	var src := String(info.source)
	if src.begins_with("devilstrike"):
		return
	if src.begins_with("attack"):
		add_devil(3.0)    # 估：sd1~3 = 3
	elif src in ["dashattack", "jumpattack"]:
		add_devil(5.0)
	elif cur_skill != null and _skill_gain < DEVIL_SKILL_GAIN_MAX:
		_skill_gain += 5.0
		add_devil(5.0)    # 估：sd8~9 = 5
