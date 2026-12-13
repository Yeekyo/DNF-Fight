extends RefCounted
## 街霸技能共用的小工具（不设 class_name，技能里 preload 使用）。

const FX := "character/fighter/effect/animation/"


## 在世界坐标 at 生成物件（skill.spawn 的偏移是相对施放者朝向的）。
static func spawn_at(skill, rel: String, at: Vector3, params := {}) -> DnfPassiveObject:
	var o = skill.owner
	var off := Vector3((at.x - o.pos.x) * o.facing, at.y - o.pos.y, at.z - o.pos.z)
	return skill.spawn(rel, off, params)


## 用 atk 文件生成独立的攻击信息（程序结算的伤害用）。
static func make_info(owner, rel: String, key: String, pct: float, fixed := 0.0) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, rel)
	a.power(pct, fixed)
	a.source = key
	return a


## 横向半径 rx、纵深半径 ry 的椭圆内的敌人（估：原版范围按椭圆判定）。
static func enemies_in(owner, center: Vector3, rx: float, ry: float) -> Array:
	var out: Array = []
	if owner.world == null:
		return out
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (t.pos.x - center.x) / maxf(1.0, rx)
		var dy: float = (t.pos.y - center.y) / maxf(1.0, ry)
		if dx * dx + dy * dy <= 1.0:
			out.append(t)
	return out
