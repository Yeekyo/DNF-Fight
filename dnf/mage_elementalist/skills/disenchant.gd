extends "res://dnf/mage_elementalist/mage_skill.gd"
## 28 驱散魔法  指令：↓↓ + Space   决斗场 Lv10，CD 30s，读条 573.68ms
## 数值：prop(0) 效果范围 480px；prop(1) 驱散数量上限 3；prop(2)/prop(3) 增加力量/智力 30；prop(4) 力智持续 20s；
##       prop(5)/prop(6)/prop(7) 敌人攻速/移速/施放速度减少 10%；prop(8) 减速持续 1s。
## ani：chr [buff motion]。无 atk/obj。
## 原版：驱散周围敌人的 buff，并降低其攻速/移速/施放速度；自身力量、智力提升。
## 实现：范围内敌人 mods.attack_rate/move_rate/cast_rate 限时乘 (1-10%)；自身力量/智力按 mage_skill.int_to_matk_pct（估）
##       折算为物攻/魔攻百分比，限时生效。
## 未实现：驱散敌人 buff（公共内核没有统一的 buff 表，无法区分 buff 与被动修正）。
## 不造成伤害，smoke hits=0 正常。


func on_start() -> void:
	begin_buff()
	if owner.world != null:   # 原版驱散魔法的地面魔法阵（disenchantarea1~4 同组，以脚底为中心；2~4 自带 0/70/140ms 空帧依次错开）
		for n in 4:
			owner.world.play_fx("character/mage/effect/animation/disenchantarea%d.ani" % (n + 1), owner.pos, owner.facing,
				{"ground": true})


func on_buff() -> void:
	var ms := prop(4, 20.0) * 1000.0
	timed_mod(ms, "phys_atk_pct", str_to_patk_pct(prop(2)))
	timed_mod(ms, "mag_atk_pct", int_to_matk_pct(prop(3)))
	var debuff_ms := prop(8, 1.0) * 1000.0
	for t in enemies():
		if absf(t.pos.x - owner.pos.x) > prop(0, 480.0):
			continue
		_debuff(t, "attack_rate", 1.0 - prop(5) / 100.0, debuff_ms)
		_debuff(t, "move_rate", 1.0 - prop(6) / 100.0, debuff_ms)
		_debuff(t, "cast_rate", 1.0 - prop(7) / 100.0, debuff_ms)


func _debuff(t, mkey: String, mul: float, ms: float) -> void:
	var m: Dictionary = t.mods
	m[mkey] = float(m.get(mkey, 1.0)) * mul
	timer(ms, Callable(), func(_o): m[mkey] = float(m.get(mkey, 1.0)) / mul)
