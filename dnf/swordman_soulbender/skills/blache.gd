extends DnfSkill
## 87 第七鬼神之怖拉修（觉醒）  指令：↑↑↓↓ + Z    Lv1  CD 140s  MP 600
## 数值（[level property]）：prop(0) = sd(0) 需要鬼神数量 2   prop(1) = lv(3) 冲击波魔法攻击力 27
##       prop(2)~prop(3) = lv(4)~lv(5) 合上大颚时魔法攻击力 266~1331   prop(4) = sd(4) 减速 / 降命中范围 930px
##       prop(5) = lv(0)×0.1 降低移动速度 25.5%   prop(6) = lv(1)×0.1 降低命中 8.8%
##       prop(7) = sd(1)×0.001 智力加成持续 30 秒   prop(8) = lv(2) 每杀一个敌人增加智力 9
##   说明文字里冲击波 / 大颚都没有“%”= 固定伤害，走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
## 原版说明：施放后出现范围缓缓变大的怖拉修沼泽，沼泽最大时怖拉修出现攻击敌人；被吞噬的鬼神（卡赞、普戾蒙、萨亚、凯贾…）
##           越多出场越快、攻击越强。
## ani：blachecast（480ms）→ blachesmash（470ms，effect blache/smash 叠加）
## obj：po/blacheswamp（贴地沼泽：blache/start 起 → swampfloor 扩散）、po/blache（body1：第 1~3 帧咆哮冲击波、第 9 帧合上大颚，
##      全屏宽 800 的判定框；appearlight 出场光、smoke 烟）
## atk：po/attackinfo/blachefirst（冲击波：浮空 200）、blachefinal（大颚：击倒）
## 实现：吞噬场上鬼神 n 个（ghost_util.devour_ghosts）→ 出场延迟 = APPEAR_MS − n×APPEAR_STEP；
##       大颚伤害在 266~1331 间按 n / prop(0)（封顶 1）插值；怖拉修在场期间范围内敌人减速 prop(5)%。
## 未实现：降低命中（内核无命中判定）、杀敌加智力（决斗场 1 对 1，杀敌即结束）。
## 估：APPEAR_MS / APPEAR_STEP、沼泽与怖拉修位置 OFFSET_X、减速持续到怖拉修消失。

const U := preload("res://dnf/swordman_soulbender/ghost_util.gd")
const OFFSET_X := 150.0
const APPEAR_MS := 2400.0      # 估：不吞噬鬼神时沼泽扩散到最大的时间
const APPEAR_STEP := 600.0     # 估：每吞噬一个鬼神提前出场
const SWAMP := "passiveobject/character/swordman/animation/blache/"

var _n := 0
var _swamp: DnfPassiveObject = null
var _blache: DnfPassiveObject = null
var _slowed: Array = []


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("blachecast", "cast")
	_n = U.devour_ghosts(owner)
	var me = self
	var delay := maxf(600.0, APPEAR_MS - _n * APPEAR_STEP)
	_swamp = spawn("po/blacheswamp", Vector3(OFFSET_X, 0, 0), {"life_ms": delay + 400.0,
		"on_end": func(o): me._appear(o)})
	_swamp.info = null
	_swamp.set_buff_fx("swamp", {"start": [{"ani": SWAMP + "start.ani", "ground": true}],
		"loop": [{"ani": SWAMP + "swampfloor.ani", "ground": true}]})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("blachesmash", "cast")
		owner.fx_once({"ani": U.EFFECT + "blache/smash.ani"})
		return
	finish()


func _appear(swamp) -> void:
	var me = self
	var full := clampf(float(_n) / maxf(1.0, prop(0, 2.0)), 0.0, 1.0)
	vars_bite = lerpf(prop(2, 266.0), prop(3, 1331.0), full)
	_blache = owner.spawn_object("po/blache", Vector3((swamp.pos.x - owner.pos.x) * owner.facing, swamp.pos.y - owner.pos.y, 0), {
		"motion": "po/animation/blache/body1", "atk": "po/attackinfo/blachefirst", "pct": 0.0, "fixed": prop(1, 27.0),
		"on_update": func(o, _dt): me._blache_update(o), "on_end": func(_o): me._release_slow()})
	_blache.info.source = key
	_blache.fx_once({"ani": SWAMP + "appearlight.ani"})
	_blache.fx_once({"ani": SWAMP + "smoke.ani"})
	for t in U.enemies_in(owner, _blache.pos, prop(4, 930.0), prop(4, 930.0) * 0.5):
		t.status.add_buff("blache_slow", 4000.0, {"move_rate": 1.0 - prop(5, 25.5) / 100.0}, true)
		_slowed.append(t)


var vars_bite := 266.0


func _blache_update(o) -> void:
	if o.ani != null and o.ani.index >= 9 and not o.vars.get("bite", false):
		o.vars["bite"] = true
		o.fx_once({"ani": SWAMP + "bite.ani"})   # 合上大颚时的咬合蓝光（3×90ms，估：进入 body1 第 9 帧时播）
		var info := DnfAttackInfo.from_file(owner.cid, "po/attackinfo/blachefinal")
		info.power(0.0, vars_bite)
		info.source = key
		o.info = info
		o.hit_count.clear()
		o.last_hit_ms.clear()


func _release_slow() -> void:
	for t in _slowed:
		if is_instance_valid(t):
			t.status.remove_buff("blache_slow")
	_slowed.clear()
