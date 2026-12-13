extends RefCounted
## 鬼泣技能共用的小工具（不设 class_name，技能里 preload 使用）。

const PO_FX := "passiveobject/character/swordman/animation/"
const EFFECT := "character/swordman/effect/animation/"


## 以 center 为中心、横向半径 rx、纵深半径 ry 的椭圆领域内的敌人（原版鬼神领域按 [static data] 的横 / 纵范围判定，椭圆为估）。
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


## 鬼神召唤物是否还在（怖拉修“吞噬鬼神”数量用）。
static func alive(o) -> bool:
	return o != null and is_instance_valid(o) and not o.dead


## 当前场上的鬼神（卡赞、萨亚、普戾蒙、凯贾）数量。
static func ghost_count(owner) -> int:
	var n := 0
	for k in ["khazan", "saya", "bremen"]:
		var s = owner.skill(k)
		if s == null:
			continue
		var o = s.get("khazan_obj") if k == "khazan" else s.get("obj")
		if alive(o):
			n += 1
	var kg = owner.skill("keiga")
	if kg != null and kg.get("on"):
		n += 1
	return n


## 吞噬鬼神：怖拉修出场时场上的鬼神全部消失（原版说明：被吞噬的鬼神数量越多，出场越快、攻击越强）。
static func devour_ghosts(owner) -> int:
	var n := 0
	for k in ["khazan", "saya", "bremen"]:
		var s = owner.skill(k)
		if s == null:
			continue
		var o = s.get("khazan_obj") if k == "khazan" else s.get("obj")
		if alive(o):
			o.kill()
			n += 1
	var kg = owner.skill("keiga")
	if kg != null and kg.get("on"):
		kg.call("stop")
		n += 1
	return n
