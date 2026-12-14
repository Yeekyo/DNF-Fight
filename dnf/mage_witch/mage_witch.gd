extends "res://dnf/mage_elementalist/mage_elementalist.gd"
## 魔道学者（女魔法师 growtype 4，武器扫把 broom，觉醒：魔术师 / 融合工艺）职业脚本。
## 继承元素师脚本：魔法师通用普攻 3 段 / 跑攻保持帧 / 跳攻（武器攻击框取扫把图层 broomc / broomd）。
## 同基础职业的通用技能复用兄弟职业脚本（DnfCharacter.JOB_SIBLINGS），专属技能写在本目录 skills/（公共工具 witch_skill.gd）。
##
## 冰冻粉末 / 死亡粉末（skills/chillingpowder.gd、deathpowder.gd）：持续期间 [普通攻击] 1~3 击、[跳跃攻击]、[前冲攻击]、
##   [天击]、[龙牙] 变成魔法攻击并加固定伤害（level property 第 1~8 项），命中按几率冰冻 / 中毒；两种粉末互相顶替。
##   这些动作换成原版粉末版 powderattack1~3 / powderjumpattack / powderdashattack / powderupperswing / powderthrust（play_ani）。
##   每次攻击叠加原版药粉光效 effect/<粉末>/attackN-1~3、jumpattack1-1~3、jumpattack2-1~3、dashattack1~3、upperswing1~3、thrust1~3；
##   前冲攻击命中时在目标身上播 effect/<粉末>/dashattackhit1、2（命中光晕 / 碎片）。
##
## 跳攻第二击（魔道学者扫把跳攻通用机制，不依赖粉末）：原版 mage.chr [etc motion] 有 jumpattacksecond.ani（扫把上挑，
##   身体攻击框）+ [etc attack info] jumpattacksecond.atk（物理、挑起 lift 350），且粉末 level property 第 5 项就是
##   “跳跃攻击第二击魔法攻击力+”，说明不带粉末时跳攻本来就有第二击，粉末只是把它变成魔法攻击。
##   触发：跳攻第一击期间按攻击键排队，第一击进行到 ATTACK_CHAIN_RATIO 后（估，与地面普攻连段同一比例）追加一击；
##   每次跳跃一次（估）。粉末期间身体动作换成 powderjumpattacksecond（攻击框更大，决斗场优先 [pvp] 版），
##   固定伤害加 lv(5)，叠加光效 jumpattack2-1~3。动作结束回到下落姿态，落地即结束（同第一击）。

const POWDER_COL := {"attack1": 1, "attack2": 2, "attack3": 3, "jumpattack": 4, "jumpattack2": 5, "dashattack": 6, "upperswing": 7, "thrust": 8}
const POWDER_FX := {"attack1": ["attack1-1", "attack1-2", "attack1-3"], "attack2": ["attack2-1", "attack2-2", "attack2-3"],
	"attack3": ["attack3-1", "attack3-2", "attack3-3"], "jumpattack": ["jumpattack1-1", "jumpattack1-2", "jumpattack1-3"],
	"jumpattack2": ["jumpattack2-1", "jumpattack2-2", "jumpattack2-3"],
	"dashattack": ["dashattack1", "dashattack2", "dashattack3"], "upperswing": ["upperswing1", "upperswing2", "upperswing3"],
	"thrust": ["thrust1", "thrust2", "thrust3"]}
const JUMP2_MOTION := "animation/jumpattacksecond"
const JUMP2_POWDER_MOTION := "animation/powderjumpattacksecond"
const JUMP2_ATK := "attackinfo/jumpattacksecond"
const DASH_HIT_FX := ["dashattackhit1", "dashattackhit2"]
## 粉末期间身体动作换成原版粉末版（攻击框更大；帧数 / 时长与普通版一致，龙牙短 100ms，前冲攻击没有保持帧、700ms 结束）。
## 在 play_ani 统一替换，普攻 / 跳攻 / 前冲攻击 / 天击 / 龙牙（技能脚本在元素师目录，共用）都经过这里。
const POWDER_ANIS := ["attack1", "attack2", "attack3", "jumpattack", "dashattack", "upperswing", "thrust"]

var jump2_used := false   # 本次跳跃是否已用过跳攻第二击（第一击开始时重置）
var _jump2_queued := false  # 第一击期间已按攻击键，进行到连段比例后出第二击
var _in_jump2 := false    # 当前 JUMP_ATTACK 是否为第二击（下一次第一击开始时清掉）


## 当前生效的粉末技能（没有返回 null）。
func powder_skill() -> DnfSkill:
	var p: Dictionary = mods.get("witch_powder", {})
	if p.is_empty() or now_ms() > float(p.get("until", 0.0)):
		return null
	return skill(String(p["key"]))


func play_ani(rel: String, speed_kind := "attack") -> DnfAni:
	var n := rel.get_file()
	if n in POWDER_ANIS and powder_skill() != null:
		rel = "animation/powder" + n
	return super.play_ani(rel, speed_kind)


func _set_basic_attack(rel: String, source: String) -> void:
	super._set_basic_attack(rel, source)
	_apply_powder(cur_atk, source)


func start_skill(s: DnfSkill) -> void:
	super.start_skill(s)
	if cur_skill == s and s.key in ["upperswing", "thrust"]:
		_apply_powder(cur_atk, s.key)


func start_jump_attack() -> void:
	super.start_jump_attack()
	jump2_used = false
	_in_jump2 = false
	_jump2_queued = false


## 跳攻第二击：身体动作 jumpattacksecond / 粉末期间 powderjumpattacksecond，攻击信息 jumpattacksecond.atk。
func start_jump_attack_second() -> void:
	state = State.JUMP_ATTACK
	state_ms = 0.0
	jump2_used = true
	_in_jump2 = true
	_jump2_queued = false
	play_ani(JUMP2_POWDER_MOTION if powder_skill() != null else JUMP2_MOTION, "attack")
	_set_basic_attack(JUMP2_ATK, "jumpattack2")


func _update_state(dt: float) -> void:
	super._update_state(dt)
	if state != State.JUMP_ATTACK or _in_jump2 or jump2_used or ani == null:
		return
	if inp.pressed(DnfInput.Key.ATTACK):   # 同地面连段：第一击期间按下即排队
		inp.consume(DnfInput.Key.ATTACK)
		_jump2_queued = true
	if _jump2_queued and ani.progress() >= DnfConst.ATTACK_CHAIN_RATIO:
		start_jump_attack_second()


func _apply_powder(info: DnfAttackInfo, source: String) -> void:
	var p := powder_skill()
	if info == null or p == null or not POWDER_COL.has(source):
		return
	info.attack_type = "magic"
	info.power_fixed += p.lv(POWDER_COL[source], 0.0)
	if p.key == "chillingpowder":
		info.element = "water"
	info.extra["witch_powder"] = p.key
	for n in POWDER_FX[source]:
		fx_once({"ani": "character/mage/effect/animation/%s/%s.ani" % [p.key, n]})


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	if info == null or dmg <= 0 or not info.extra.has("witch_powder"):
		return
	var p: DnfSkill = skill(String(info.extra["witch_powder"]))
	if p != null and p.has_method("on_powder_hit"):
		p.on_powder_hit(target)
	# 粉末前冲攻击命中：目标身上播命中光晕 / 碎片（原版 dashattackhit1/2，图像锚点在角色身体中心，估）
	if p != null and info.source == "dashattack" and world != null and is_instance_valid(target):
		for n in DASH_HIT_FX:
			world.play_fx("character/mage/effect/animation/%s/%s.ani" % [p.key, n], target.pos, facing)
