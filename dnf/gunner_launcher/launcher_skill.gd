extends DnfSkill
## 枪炮师重火器技能共用（不设 class_name）：原版重火器的身体动作是神枪手通用的 subweapon* 动作，
## 武器本体与枪口火光由 data/skill_fx.json（tools/build_skill_fx.py，按技能 key 过滤）叠加。
## 单发重火器：subweaponfrontonce1（取出 400ms）→ 出手 → subweaponfrontonce2（收起 400ms）。


func begin_once(rel := "subweaponfrontonce1") -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play(rel)


## once1 结束 → once2 并回调 on_fire()；返回 false 表示已在收招阶段。
func once_ani_end(rel := "subweaponfrontonce2") -> bool:
	if phase == 0:
		phase = 1
		play(rel)
		on_fire()
		return true
	return false


func on_fire() -> void:
	pass


## 潜能爆发（subweaponstuckdown）期间重火器伤害加成：mods.heavy_pct（%）。本文件的子类（枪炮师重火器）生成的物件都乘上。
func heavy_mult() -> float:
	return 1.0 + float(owner.mods.get("heavy_pct", 0.0)) / 100.0


func spawn(obj_rel: String, offset := Vector3.ZERO, params := {}) -> DnfPassiveObject:
	var p: Dictionary = params.duplicate()
	var m := heavy_mult()
	if m != 1.0:
		if p.has("pct"):
			p["pct"] = float(p["pct"]) * m
		if p.has("fixed"):
			p["fixed"] = float(p["fixed"]) * m
	return super.spawn(obj_rel, offset, p)


func make_info(rel: String, pct: float, fixed := 0.0) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, rel)
	a.power(pct, fixed)
	a.source = key
	return a


func front_enemy(range_x: float, range_y := 150.0):
	if owner.world == null:
		return null
	var best = null
	var best_d := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if dx < -10.0 or dx > range_x or absf(t.pos.y - owner.pos.y) > range_y:
			continue
		if dx < best_d:
			best_d = dx
			best = t
	return best


static func fx_path(rel: String) -> String:
	return "character/gunner/effect/animation/%s.ani" % rel
