extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 圣骑士技能共用小工具（不设 class_name；技能脚本 extends 本文件）。继承驱魔师的 exorcist_skill.gd（范围判定、程序结算、光效路径）。
## 圣骑士的增益 / 回复技能原版是“一定范围内的 1 名队员”，决斗场 1v1 没有队友，只作用于自己（有效范围 sd(0) 不用）。

## 物件动画的 pvf 路径（buff_fx / play_fx 用）：passiveobject/character/priest/animation/<rel>.ani
static func po_fx(rel: String) -> String:
	return "passiveobject/character/priest/animation/%s.ani" % rel


## 原版 buff 施放：chr 的 buff 动作（按施放速度）+ 施放光效。
func begin_buff(cast_fx: Array) -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	for e in cast_fx:
		owner.fx_once(e)


## 限时改面板（物防 / 魔防 / HP 上限等不走 mods 的数值）：复制 stats 后加值，到时减回。
## 同 key 重复施放：add_timer 先立即执行旧的还原，再加新值（刷新，不叠加）。
func stat_buff(key: String, ms: float, adds: Dictionary) -> void:
	var o = owner
	o.status.add_timer(ms, func(): _stat_revert(o, adds), "statbuff_" + key)
	o.stats = o.stats.duplicate()
	for k in adds:
		o.stats[k] = float(o.stats.get(k, 0.0)) + float(adds[k])


static func _stat_revert(o, adds: Dictionary) -> void:
	o.stats = o.stats.duplicate()
	for k in adds:
		o.stats[k] = float(o.stats.get(k, 0.0)) - float(adds[k])


## 回复 HP（死亡后不回）。
func heal(amount: float) -> void:
	if owner.state != DnfCharacter.State.DEAD and amount > 0.0:
		owner.hp = minf(owner.hp_max, owner.hp + amount)


## 程序结算一次魔法攻击（落雷、光线等没有攻击框的伤害），返回伤害。
func strike(t, info: DnfAttackInfo) -> int:
	if t == null or owner.world == null or t.state == DnfCharacter.State.DEAD:
		return 0
	return owner.world.apply_hit(owner, t, info)
