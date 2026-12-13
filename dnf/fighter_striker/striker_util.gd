extends RefCounted
## 散打技能共用的小工具（不设 class_name，技能里 preload 使用）。


## 当前 ani 帧的攻击框是否碰到 target 的受击框（不依赖 cur_atk，用于投技的抓取判定）。
static func atk_touches(owner, target) -> bool:
	return owner.atk_touches(target)  # 内核 DnfCharacter.atk_touches


## 当前攻击框碰到的第一个可抓取敌人。
static func find_grab_target(owner):
	return owner.find_grab_target()  # 内核 DnfCharacter.find_grab_target


## 前方（朝向侧）横向 range_x、纵深 range_y 内最近的敌人；max_z>0 时排除高于 max_z 的目标。
static func nearest_enemy(owner, range_x: float, range_y: float, front_only := true, max_z := -1.0):
	if owner.world == null:
		return null
	var best = null
	var best_d := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD or t.is_invincible():
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if front_only and dx < -10.0:
			continue
		if absf(dx) > range_x or absf(t.pos.y - owner.pos.y) > range_y:
			continue
		if max_z > 0.0 and t.pos.z > max_z:
			continue
		if absf(dx) < best_d:
			best_d = absf(dx)
			best = t
	return best


## 用 atk 文件生成一个独立的攻击信息（投技落地、程序结算的伤害用）。
static func make_info(owner, rel: String, key: String, pct: float, fixed := 0.0) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, rel)
	a.power(pct, fixed)
	a.source = key
	return a
