extends DnfSkill
## 驱魔师技能共用小工具（不设 class_name；技能脚本 extends 本文件）。
## 圣职者是新基础职业，没有已细化的兄弟职业可复用，常用的“动作序列 / 符咒投掷 / 范围物件 / 程序结算伤害”放在这里。

const ATK_DIR := "attackinfo/"


## 用 atk 文件生成一个独立的攻击信息（程序结算、物件用）。
func make_info(rel: String, pct: float, fixed := 0.0) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_file(owner.cid, rel)
	a.power(pct, fixed)
	a.source = key
	return a


## 没有 atk 文件的程序攻击（落雷符的闪电等）。
func info_from(d: Dictionary, pct: float, fixed := 0.0) -> DnfAttackInfo:
	var a := DnfAttackInfo.from_dict(d)
	a.power(pct, fixed)
	a.source = key
	return a


## 在世界坐标 at（相对自己朝向）生成物件；offset.x 按朝向镜像。
func spawn_at(obj_rel: String, offset: Vector3, params := {}) -> DnfPassiveObject:
	return spawn(obj_rel, offset, params)


## 前方 range_x 内最近的敌人（纵深 range_y），没有返回 null。
func front_enemy(range_x: float, range_y := 120.0, front_only := true):
	if owner.world == null:
		return null
	var best = null
	var best_d := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if front_only and dx < -10.0:
			continue
		if absf(dx) > range_x or absf(t.pos.y - owner.pos.y) > range_y:
			continue
		if absf(dx) < best_d:
			best_d = absf(dx)
			best = t
	return best


## 范围内（以 center 为圆心的 x / y 椭圆）的敌人。
func enemies_in(center: Vector3, rx: float, ry: float) -> Array:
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


## 让多个物件共用一份命中记录：同一目标在这些物件之间总共只吃 max_hits 次。
static func share_hits(objs: Array, max_hits := 1) -> void:
	var shared := {}
	for o in objs:
		if o != null:
			o.hit_count = shared
			o.max_hits = max_hits


## 自身方向键按住（相对朝向的前 / 后、绝对的上 / 下）——蓄气类技能用技能键是否仍按住判断。
func skill_key_held() -> bool:
	return owner.inp.is_held(DnfInput.Key.SKILL)


## 力量 / 智力 → 物攻 / 魔攻百分比（估：与元素师相同的换算，10 点 ≈ +1%）。
static func stat_to_pct(n: float) -> float:
	return n * 0.1


## 身上光效（buff_fx）：character/priest/effect/animation/<dir>/<name>.ani
static func fx_path(rel: String) -> String:
	return "character/priest/effect/animation/%s.ani" % rel


# ------------------------------------------------------------------ 符咒投掷（破魔符 / 压制符 / 落雷符 / 朱雀符）
## 原版动作：animation/throwtalisman1（4 帧 280ms 起手）→ throwtalisman2（3 帧 210ms 出手）。
## 用法：on_start 里 begin_throw()；子类实现 on_throw()（出手瞬间），on_ani_end 交给 throw_ani_end()。
func begin_throw() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("throwtalisman1")


func throw_ani_end() -> bool:
	if phase == 0:
		phase = 1
		play("throwtalisman2")
		on_throw()
		return true
	return false


func on_throw() -> void:
	pass
