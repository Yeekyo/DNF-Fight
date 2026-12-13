extends DnfSkill
## 38 涂毒  指令：→→ + Space    决斗场 Lv20  CD 40s  施放时间 400ms
## 数值：prop(0) = lv(0)×0.001 持续 20 秒   prop(1) = lv(1)×0.1 中毒几率 100%   prop(2) = lv(3)×0.001 中毒 0.5 秒
##       prop(3) = lv(4) 中毒攻击力 65（每秒）   prop(4) = lv(2) 中毒 Lv79
## 行为：施放动作（chr [buff motion]）后 prop(0) 秒内，自己的攻击命中时按几率使目标中毒（fighter_streetfighter.gd on_attack_hit 调用 poison()）。
## 估：中毒 0.5 秒短于持续伤害间隔 1 秒，按至少 1 秒施加（否则一次也不结算）；女格斗没有涂毒的身体光效（只有男格斗 atenchantpoison）。

const MIN_MS := 1000.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play(owner.motion("buff") if owner.motion("buff") != "" else "animation/summon2", "cast")


func on_ani_end() -> void:
	owner.status.add_buff("enchantpoison", prop(0, 20.0) * 1000.0, {})
	finish()


func is_on() -> bool:
	return owner.status.buffs.has("enchantpoison")


func poison(target) -> void:
	try_status(target, prop(1, 100.0), "poison", maxf(prop(2, 0.5) * 1000.0, MIN_MS), {"dmg": prop(3, 65.0), "level": prop(4, 79.0)})
