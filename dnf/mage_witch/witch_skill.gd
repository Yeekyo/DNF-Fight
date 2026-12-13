extends "res://dnf/mage_elementalist/mage_skill.gd"
## 魔道学者技能共用小工具（不设 class_name；技能脚本 extends 本文件）。继承元素师的施法流程（读条 → 释放，mage_skill.gd）。
##
## 失败 / 成功 / 大成功（魔道学者的“法米利尔”技能）：skl [static data] 前 3 项 ×0.1 = 失败率 / 成功率 / 大成功率（%）。
## 成功预感（被动 successpremonition）：结果为成功 / 大成功时 lv(0)×0.1% 几率发动，持续 sd(0)~sd(8)ms（随机），
##   期间下一个有成功率的技能成功率 +lv(1)×0.1%、大成功率 +lv(2)×0.1%（从失败率里扣，估），用掉一次即消失。
## 结果光效：character/mage/effect/animation/familiar/flash<fail|success1|great1>.ani（施放者头顶，原版法米利尔的结果提示）。

const FX := "character/mage/effect/animation/"
const FAIL := "fail"
const SUCCESS := "success"
const GREAT := "great"


## 掷一次结果。i0..i2 = 失败 / 成功 / 大成功率在 [static data] 里的下标（大多数技能是 0 / 1 / 2）。
func roll_result(i0 := 0, i1 := 1, i2 := 2) -> String:
	var fail := sd(i0, 300.0) * 0.1
	var succ := sd(i1, 500.0) * 0.1
	var great := sd(i2, 200.0) * 0.1
	var pre: Dictionary = owner.mods.get("witch_premonition", {})
	if not pre.is_empty() and owner.now_ms() <= float(pre.get("until", 0.0)):
		var add_s := float(pre.get("succ", 0.0))
		var add_g := float(pre.get("great", 0.0))
		fail = maxf(0.0, fail - add_s - add_g)
		succ += add_s
		great += add_g
		owner.mods.erase("witch_premonition")
	var r: float = rng().randf_range(0.0, maxf(0.01, fail + succ + great))
	var res := FAIL if r < fail else (SUCCESS if r < fail + succ else GREAT)
	_after_result(res)
	return res


func _after_result(res: String) -> void:
	var fx: String = {FAIL: "familiar/flashfail.ani", SUCCESS: "familiar/flashsuccess1.ani", GREAT: "familiar/flashgreat1.ani"}[res]
	owner.fx_once({"ani": FX + fx, "dy": 20.0})
	if res == FAIL:
		return
	var p: DnfSkill = owner.skill("successpremonition")
	if p == null or owner.world == null or not owner.world.roll(p.lv(0, 333.0) * 0.1):
		return
	var ms: float = owner.world.rng.randf_range(p.sd(0, 5000.0), p.sd(8, 15000.0))
	owner.mods["witch_premonition"] = {"succ": p.lv(1, 20.0) * 0.1, "great": p.lv(2, 20.0) * 0.1, "until": owner.now_ms() + ms}
	owner.fx_once({"ani": FX + "familiar/flashgreat2.ani", "dy": 20.0})


## 按结果取值（失败 / 成功 / 大成功）。
static func pick(res: String, fail_v, succ_v, great_v):
	return fail_v if res == FAIL else (succ_v if res == SUCCESS else great_v)


## 程序结算用的攻击信息（atk 文件，空 = 魔法无属性）。
func make_info(rel: String, pct: float, fixed := 0.0, element := "") -> DnfAttackInfo:
	var a: DnfAttackInfo = DnfAttackInfo.from_file(owner.cid, rel) if rel != "" else DnfAttackInfo.from_dict({"attack_type": "magic"})
	a.power(pct, fixed)
	if element != "":
		a.element = element
	a.source = key
	return a


## 椭圆范围内的敌人。
func enemies_in(center: Vector3, rx: float, ry: float) -> Array:
	var out: Array = []
	for t in enemies():
		if not is_instance_valid(t) or t.state == DnfCharacter.State.DEAD or t.hp <= 0.0:
			continue
		var dx: float = (t.pos.x - center.x) / maxf(1.0, rx)
		var dy: float = (t.pos.y - center.y) / maxf(1.0, ry)
		if dx * dx + dy * dy <= 1.0:
			out.append(t)
	return out


## 给目标临时改一项属性，ms 后还原；同一 tag 重复施加刷新时间、不叠加。
static func stat_debuff(t, stat_name: String, delta: float, ms: float, tag: String) -> void:
	if t == null or not is_instance_valid(t):
		return
	var k := "witch_debuff_" + tag
	var cur: Dictionary = t.mods.get(k, {})
	if cur.is_empty():
		t.stats = t.stats.duplicate()
		t.stats[stat_name] = float(t.stats.get(stat_name, 0.0)) + delta
		cur = {"stat": stat_name, "delta": delta, "until": 0.0}
		t.mods[k] = cur
	cur["until"] = t.now_ms() + ms
	t.status.add_timer(ms, func() -> void:
		var c: Dictionary = t.mods.get(k, {})
		if c.is_empty() or t.now_ms() + 1.0 < float(c["until"]):
			return
		t.stats[String(c["stat"])] = float(t.stats.get(String(c["stat"]), 0.0)) - float(c["delta"])
		t.mods.erase(k))
