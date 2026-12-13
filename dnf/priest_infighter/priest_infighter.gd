extends "res://dnf/priest_exorcist/priest_exorcist.gd"
## 蓝拳圣使（圣职者 growtype 2，武器十字架 cross，觉醒：神之手 / 泯灭神击）职业脚本。
## 继承驱魔师脚本；圣职者通用技能（空斩打、虎袭、落凤锤、直拳冲击、勾拳追击、恶魔之手、武器祝福等）复用驱魔师脚本。
## 专属技能在 skills/*.gd（共用 infighter_skill.gd，派生体系见该文件头）。
##
## 普通攻击：蓝拳用拳头（十字架背在身后）。chr 的 [attack motion] 是圣职者通用的十字架挥击，原版程序按转职换成
##   [etc motion] 的 InfighterAttack12（刺拳，第 1、2 击共用）/ 3（直拳）/ 4（上勾拳）/ 5（重拳），攻击信息 attackinfo/infighterattack1~5（估：5 段的对应关系）。
## 极限燃烧（觉醒被动 dryout）：神击系技能中可强制中断并立即施放另一个神击系技能；冷却 [cool time] 33 秒，被施放的技能 MP 消耗 −5%。
##   “攻击力增加比率 100%”理解为伤害倍率不变（估）。
## 幻影化身：自己的攻击命中时转发给 shadowboxer.gd 追击。

const BOXING := ["animation/infighterattack12", "animation/infighterattack12", "animation/infighterattack3",
	"animation/infighterattack4", "animation/infighterattack5"]

var _dryout_cd := 0.0


func motion(name: String, idx := 0) -> String:
	if name == "attack" and idx < BOXING.size():
		return BOXING[idx]
	return super.motion(name, idx)


func motion_count(name: String) -> int:
	if name == "attack":
		return BOXING.size()
	return super.motion_count(name)


func attack_info_rel(name: String, idx := 0) -> String:
	if name == "attack" and idx < BOXING.size():
		return "attackinfo/infighterattack%d" % (idx + 1)
	return super.attack_info_rel(name, idx)


func _update_state(dt: float) -> void:
	_dryout_cd = maxf(0.0, _dryout_cd - dt)
	super._update_state(dt)


func dryout_ready() -> bool:
	return skill("dryout") != null and _dryout_cd <= 0.0


func start_skill(s: DnfSkill) -> void:
	var prev: DnfSkill = cur_skill if state == State.SKILL else null
	if prev != null and prev != s and prev.key in SHINE_KEYS and s.key in SHINE_KEYS and not s.key in prev.cancel_into:
		var d = skill("dryout")
		_dryout_cd = d.cool_ms() if d != null and d.cool_ms() > 0.0 else 33000.0
		mp = minf(mp_max, mp + s.mp_cost() * (d.lv(0, 5.0) if d != null else 5.0) / 100.0)
	super.start_skill(s)


const SHINE_KEYS := ["duckingstraight", "duckingbodyblow", "duckingupper", "gorgeouscombination", "holycounter",
	"choppinghammer", "machinegunjab", "sidewind", "divinecrush"]


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	var sb = skill("shadowboxer")
	if sb != null and sb.has_method("on_owner_hit"):
		sb.on_owner_hit(target, info)
