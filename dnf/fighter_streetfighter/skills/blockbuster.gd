extends DnfSkill
## 60 砖袭  指令：↑→ + Z    决斗场 Lv26  CD 10s
## 数值：prop(0) = lv(0) 砖块攻击力 194%（武器物攻）   prop(1) = lv(1)×0.1 砖块眩晕几率 100%   prop(2) = lv(3)×0.001 眩晕 2.578 秒
##       prop(3) = lv(2) 眩晕 Lv77   prop(4) = lv(4) 砖块碎片魔法攻击力 173（固定伤害）   prop(5) = lv(5)×0.1 碎片眩晕几率 60%
##       prop(6) = lv(6) 碎片眩晕 Lv77   prop(7) = lv(7)×0.001 碎片眩晕 2.062 秒
## ani：animation/blockbuster（7 帧 460ms，第 3~4 帧攻击框 前方 8~116px）；atk attackinfo/blockbuster（物理）
## obj：po/blockbustersub（砖块碎片：第 1 帧 ±100px 范围；atk blockbustersub）；效果 blockbusterblock1、blockbusterglow
## 行为：用砖块砸前方敌人（按几率眩晕），砸中后砖块在目标处碎裂，碎片打周围敌人（按几率眩晕；被砸的目标不再吃碎片）。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["broken"] = false
	play("blockbuster")
	set_attack("attackinfo/blockbuster", prop(0, 194.0))


func on_hit(target, info: DnfAttackInfo, _dmg: int) -> void:
	if info.attack_type == "magic":   # 碎片
		try_status(target, prop(5, 60.0), "stun", prop(7, 2.062) * 1000.0, {"level": prop(6, 77.0)})
		return
	try_status(target, prop(1, 100.0), "stun", prop(2, 2.578) * 1000.0, {"level": prop(3, 77.0)})
	if vars.get("broken", false):
		return
	vars["broken"] = true
	var at := Vector3(target.pos.x, target.pos.y, 0)
	owner.world.play_fx(U.FX + "blockbusterblock1.ani", at, owner.facing, {})
	owner.world.play_fx(U.FX + "blockbusterglow.ani", at, owner.facing, {})
	var s := U.spawn_at(self, "po/blockbustersub", at, {"pct": 0.0, "fixed": prop(4, 173.0), "max_hits": 1})
	s.hit_count[target.get_instance_id()] = 1


func on_ani_end() -> void:
	finish()
