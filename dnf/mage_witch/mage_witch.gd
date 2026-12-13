extends "res://dnf/mage_elementalist/mage_elementalist.gd"
## 魔道学者（女魔法师 growtype 4，武器扫把 broom，觉醒：魔术师 / 融合工艺）职业脚本。
## 继承元素师脚本：魔法师通用普攻 3 段 / 跑攻保持帧 / 跳攻（武器攻击框取扫把图层 broomc / broomd）。
## 同基础职业的通用技能复用兄弟职业脚本（DnfCharacter.JOB_SIBLINGS），专属技能写在本目录 skills/（公共工具 witch_skill.gd）。
##
## 冰冻粉末 / 死亡粉末（skills/chillingpowder.gd、deathpowder.gd）：持续期间 [普通攻击] 1~3 击、[跳跃攻击]、[前冲攻击]、
##   [天击]、[龙牙] 变成魔法攻击并加固定伤害（level property 第 1~8 项），命中按几率冰冻 / 中毒；两种粉末互相顶替。
##   每次攻击叠加原版药粉光效 effect/<粉末>/attackN-1~3、jumpattack1-1~3、dashattack1~3、upperswing1~3、thrust1~3。

const POWDER_COL := {"attack1": 1, "attack2": 2, "attack3": 3, "jumpattack": 4, "dashattack": 6, "upperswing": 7, "thrust": 8}
const POWDER_FX := {"attack1": ["attack1-1", "attack1-2", "attack1-3"], "attack2": ["attack2-1", "attack2-2", "attack2-3"],
	"attack3": ["attack3-1", "attack3-2", "attack3-3"], "jumpattack": ["jumpattack1-1", "jumpattack1-2", "jumpattack1-3"],
	"dashattack": ["dashattack1", "dashattack2", "dashattack3"], "upperswing": ["upperswing1", "upperswing2", "upperswing3"],
	"thrust": ["thrust1", "thrust2", "thrust3"]}


## 当前生效的粉末技能（没有返回 null）。
func powder_skill() -> DnfSkill:
	var p: Dictionary = mods.get("witch_powder", {})
	if p.is_empty() or now_ms() > float(p.get("until", 0.0)):
		return null
	return skill(String(p["key"]))


func _set_basic_attack(rel: String, source: String) -> void:
	super._set_basic_attack(rel, source)
	_apply_powder(cur_atk, source)


func start_skill(s: DnfSkill) -> void:
	super.start_skill(s)
	if cur_skill == s and s.key in ["upperswing", "thrust"]:
		_apply_powder(cur_atk, s.key)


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
