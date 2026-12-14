extends DnfSkill
## 55 抓轰炮（柔道被动）  Lv1（满级 1）
## 原版说明：对无法抓取的敌人使用抓技时，可以强力推开敌人并给予敌人一定伤害。推开敌人时会产生冲击波，
##   冲击波的攻击力与技能本身的攻击力相同（[basic explain]：适用 [背摔]、[抛投]、[螺旋彗星落]）。
##   “施放[雷霆背摔]、[背摔强化]、[摔技强化]时不出现[轰雷击]效果”——这几个技能本作没有，不处理。
## 数值：skl 没有 [level property]，只有通用段 [level info] lv(0)=100 / lv(1)=110，含义不明：
##   估 lv(0) = 推开伤害占技能抓取攻击力的 %，lv(1) 未用。[static data] 决斗场 [300, 100, 700, 300]（地下城最后一项 500），
##   含义不明，未用（估：可能是推开距离 / 硬直等）。[shake screen] 5, 250 本作没有震屏接口，未做。
## 攻击：character/fighter/attackinfo/grabcannon.atk（推 500、浮空 100、[stuck] −1000，打击音 SUPLEX_HIT）；
##   冲击波 passiveobject/character/fighter/grabcannonsub.obj（basic motion grabcannonsub.ani 5×90ms 攻击框，
##   击倒、推 300 浮空 100，图 character/fighter/effect/grabcannon）。由 data_extra.txt 补收录。
## 实现：柔道家职业脚本 find_grab_target() 找不到可抓目标时调用 try_cannon()：当前技能是背摔 / 抛投 / 螺旋彗星落，
##   且攻击框碰到了无法抓取的敌人（浮空、被其他人抓住以外的不可抓状态；倒地 / 无敌 / 死亡除外）→ 每次施放只触发一次：
##   以 grabcannon.atk 结算技能抓取攻击力 × lv(0)%（估），同时在该敌人脚下生成 grabcannonsub 冲击波（攻击力 = 技能抓取攻击力，
##   打周围其他敌人；被推开的目标不再吃冲击波，估）。抓技本身照常按空抓收招。
## 技能抓取攻击力：背摔 prop(0)% + prop(1)；抛投 prop(0)（固定）；螺旋彗星落 prop(0)（固定）。

const SKILLS := ["suplex", "throwenemy", "spire"]
const SHAKE := Vector2(5, 250)   # 原版 grabcannon.skl [shake screen]：强度 5、250ms


## 抓取失败时由职业脚本调用。返回是否触发。
func try_cannon() -> bool:
	var sk = owner.cur_skill
	if sk == null or not sk.key in SKILLS or sk.vars.get("grabcannon", false) or owner.world == null:
		return false
	var t = _touched_ungrabbable()
	if t == null:
		return false
	sk.vars["grabcannon"] = true
	var p := _skill_power(sk)
	var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/grabcannon")
	var k := lv(0, 100.0) / 100.0
	info.power(p.x * k, p.y * k)
	info.source = sk.key
	if owner.world.can_hit(owner, t, info):
		var dmg: int = owner.world.apply_hit(owner, t, info)
		owner.on_attack_hit(t, info, dmg)
	owner.world.request_shake(SHAKE.x, SHAKE.y)   # skl [shake screen] 5, 250：推开时震屏（时机估）
	var w: DnfPassiveObject = owner.spawn_object("po/grabcannonsub", Vector3.ZERO, {"pct": p.x, "fixed": p.y, "max_hits": 1})
	w.pos = Vector3(t.pos.x, t.pos.y, 0.0)
	w.position = Vector2(w.pos.x, w.pos.y)
	if w.info != null:
		w.info.source = sk.key
	w.hit_count[t.get_instance_id()] = 1
	return true


func _touched_ungrabbable():
	for t in owner.world.enemies_of(owner):
		if t.state in [DnfCharacter.State.DOWN, DnfCharacter.State.GETUP, DnfCharacter.State.GRABBED, DnfCharacter.State.DEAD] \
				or t.is_invincible():
			continue
		if owner.atk_touches(t):
			return t
	return null


## 技能抓取攻击力：x = 物攻 %，y = 固定值。
func _skill_power(sk) -> Vector2:
	match sk.key:
		"suplex":
			return Vector2(sk.prop(0, 178.0), sk.prop(1, 178.0))
		"throwenemy":
			return Vector2(0.0, sk.prop(0, 163.0))
		"spire":
			return Vector2(0.0, sk.prop(0, 478.0))
	return Vector2.ZERO
