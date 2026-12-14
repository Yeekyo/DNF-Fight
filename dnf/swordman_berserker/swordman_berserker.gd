extends "res://dnf/swordman_weaponmaster/swordman_weaponmaster.gd"
## 狂战士（鬼剑士 growtype 3，觉醒：狱血魔神 / 魔狱血刹）职业脚本。
## 继承剑魂脚本（鬼剑士通用动作、武器类型默认太刀）。
## 武器（2026-12-13）：与剑魂相同，可选短剑 / 太刀 / 巨剑 / 钝器 / 光剑（攻速、攻击框、外观同剑魂）；短剑 / 太刀 / 巨剑 / 钝器精通是鬼剑士通用技能，
## 原版决斗场技能树里本职业为 10 级（剑魂 1 级 + 武器奥义），装备对应武器时生效；没有光剑精通。
##鬼剑士通用技能复用剑魂脚本，血之狂暴、嗜魂之手等专属技能暂用通用实现，待细化。


# ------------------------------------------------------------------ 血之狂暴（frenzy.gd）
## 血之狂暴中普通攻击变成二刀流：动作 frenzy1~4、攻击信息 attackinfo/frenzy1~4、4 段（原版说明“普通攻击转变成二刀流攻击”）。
func _frenzy_on() -> bool:
	var f = skill("frenzy")
	return f != null and f.on


func motion(name: String, idx := 0) -> String:
	if name == "attack" and _frenzy_on():
		return "animation/frenzy%d" % (idx + 1)
	return super.motion(name, idx)


func motion_count(name: String) -> int:
	if name == "attack" and _frenzy_on():
		return 4
	return super.motion_count(name)


func attack_info_rel(name: String, idx := 0) -> String:
	if name == "attack" and _frenzy_on():
		return "attackinfo/frenzy%d" % (idx + 1)
	return super.attack_info_rel(name, idx)


func on_attack_hit(target, info: DnfAttackInfo, dmg: int, from_object = null) -> void:
	super.on_attack_hit(target, info, dmg, from_object)
	if from_object == null and info != null and info.source.begins_with("attack") and _frenzy_on():
		skill("frenzy").on_basic_hit(target)
	var hb = skill("hellbenter")
	if hb != null:
		hb.on_owner_hit(target)   # 魔狱血刹吸收血气（吸收状态中任意命中）


func hellbenter_absorbing() -> bool:
	var hb = skill("hellbenter")
	return hb != null and hb.absorbing


## 血之狂暴对嗜魂之手 / 怒气爆发 / 十字斩的加成：施放时减冷却，技能期间 damage_pct 加成（技能结束后生成物的伤害不含加成，估）。
var _frenzy_pct := 0.0


func start_skill(s: DnfSkill) -> void:
	super.start_skill(s)
	var f = skill("frenzy")
	if f == null or cur_skill != s:
		return
	var b: Vector2 = f.skill_bonus(s.key)
	if b == Vector2.ZERO:
		return
	s.cooldown_ms = maxf(0.0, s.cooldown_ms - b.y)
	_frenzy_pct = b.x
	mods["damage_pct"] = float(mods.get("damage_pct", 0.0)) + _frenzy_pct


func end_skill(s: DnfSkill, interrupted: bool) -> void:
	if cur_skill == s and _frenzy_pct != 0.0:
		mods["damage_pct"] = float(mods.get("damage_pct", 0.0)) - _frenzy_pct
		_frenzy_pct = 0.0
	super.end_skill(s, interrupted)
