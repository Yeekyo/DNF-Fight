extends DnfSkill
## 83 变身贝亚娜（觉醒）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 200s，MP 1000，施放 800ms
## skl：“变身成魔斗士的终极形态——贝亚娜进行战斗。变身时获得新技能：苍天击（浮空，Z）、天地碎霸（范围斩击，←→ + Z）、
##       贝亚娜炫纹；[苍天击] 和 [天地碎霸] 可在普通攻击中强制使用。”
## 数值（level row [20000, 133, 2160, 100, 100, 80, 40, 80, 100, 48, 96, 92, 120, 500, 60, 240, 3, 2000]，static [4, …, 7000, …]）
##   level property 有 19 个三元组、18 个占位符：攻速、移速各一个三元组（lv3、lv4），说明里合成一行显示。按占位符反推：
##   sd0=4 变身需要的炫纹数；lv0 持续 20 秒；lv1=133 贝亚娜 HP 量（估：% 最大 HP 的护盾量，打空即解除变身）；
##   lv2 物防 +2160；lv3/lv4 ×0.1 攻速 / 移速 +10%；普攻 1 击 lv6=40 ×2、2 击 lv7=80、3 击 lv8=100；跑攻 lv9=48 × lv16=3 段；
##   跳攻 lv10=96；贝亚娜炫纹 lv11=92；苍天击 lv12=120、浮空力 lv13×0.2=100%、冷却 lv17×0.001=2 秒；
##   天地碎霸 斩击 lv14=60、爆炸 lv15=240、冷却 sd3×0.001=7 秒。普攻 / 技能数值都是固定伤害（说明里没有 %），走 fixed_part 通道。
## 动作：changebellatrixcast（420ms）→ changebellatrixup（2.3s，变身演出，期间无敌）→ 变身；变身期间身体动作换成
##       animation/bellatrix/*none.ani（职业脚本 motion() 覆写），普攻 / 跑攻 / 跳攻用 bellatrix*.atk。
##       结束时播 returnbellatrix（能控制时）。dodge 光效层（*dodge.ani，加色）未叠加（估）。
## 贝亚娜炫纹：变身期间普攻第 3 击命中时，向命中的敌人发射一个贝亚娜炫纹（chaserbellatrix.obj，固定 lv11）（估：触发时机）。
## 估：HP 量的含义、炫纹触发时机、演出期间无敌。

const MOVE := preload("res://dnf/mage_battlemage/skills/bellatrix_move.gd")
const SWING_CMD := ["(LEFT)", ",", "(RIGHT)", ",", "(SKILL)"]

var upper: DnfSkill
var swing: DnfSkill
var pool := 0.0


func setup() -> void:
	upper = _sub("bellatrixupper", lv(17, 2000.0), ["(SKILL)"])
	swing = _sub("bellatrixswing", sd(3, 7000.0), SWING_CMD)


func _sub(k: String, cd_ms: float, cmd: Array) -> DnfSkill:
	var s: DnfSkill = MOVE.new()
	s._init_skill(owner, {"id": -1, "key": k, "level": 1, "command": cmd, "cool_time_ms": cd_ms, "mp": 0.0,
		"type": "[active]", "name": "苍天击" if k == "bellatrixupper" else "天地碎霸"})
	s.bell = self
	s.setup()
	return s


func extra_condition() -> bool:
	return not owner.bellatrix_on and owner.chasers.size() >= int(sd(0, 4.0))


func on_start() -> void:
	owner.consume_chasers(int(sd(0, 4.0)))
	owner.vel = Vector3.ZERO
	play("animation/changebellatrixcast", "cast")
	owner.invincible_ms = 5000.0


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("animation/changebellatrixup", "cast")
		return
	_transform()
	owner.invincible_ms = 0.0
	finish()


func on_end(interrupted: bool) -> void:
	if interrupted and phase < 2 and not owner.bellatrix_on:
		owner.invincible_ms = 0.0


func _transform() -> void:
	phase = 2
	var o = owner
	o.bellatrix_on = true
	o.bell = self
	pool = o.hp_max * lv(1, 133.0) / 100.0
	o.status.add_buff("buff_bellatrix", lv(0, 20000.0), {"attack_rate": 1.0 + lv(3, 100.0) * 0.001,
		"move_rate": 1.0 + lv(4, 100.0) * 0.001})
	o.add_stat("physical defense", lv(2, 2160.0))
	var gen := int(o.mods.get("_bell_gen", 0)) + 1
	o.mods["_bell_gen"] = gen
	o.status.add_timer(lv(0, 20000.0), func():
		if int(o.mods.get("_bell_gen", 0)) == gen:
			revert())


## 解除变身（时间到 / HP 量打空 / 死亡）。
func revert() -> void:
	var o = owner
	if not o.bellatrix_on:
		return
	o.bellatrix_on = false
	o.mods["_bell_gen"] = int(o.mods.get("_bell_gen", 0)) + 1
	o.status.remove_buff("buff_bellatrix")
	o.add_stat("physical defense", -lv(2, 2160.0))
	if o.state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]:
		o.play_ani("animation/returnbellatrix", "none")
		o.status.add_timer(o.ani.total_ms(), func():
			if o.state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]:
				o.to_state(DnfCharacter.State.STAY))
	elif o.state == DnfCharacter.State.SKILL and o.cur_skill is MOVE:
		o.end_skill(o.cur_skill, true)
		o.to_state(DnfCharacter.State.STAY)


## 变身期间的输入：天地碎霸（←→ + Z）优先，其次苍天击（Z）；快捷栏 / 其它技能禁用。
func try_bellatrix_skill() -> bool:
	owner.inp.slot_queue.clear()
	for s in [swing, upper]:
		if s.can_use() and s.want_trigger(owner.inp):
			owner.start_skill(s)
			return true
	return false


## 普攻固定伤害（source → 数值）。
func basic_fixed(source: String) -> float:
	match source:
		"attack1": return lv(6, 40.0)
		"attack2": return lv(7, 80.0)
		"attack3": return lv(8, 100.0)
		"dashattack": return lv(9, 48.0)
		"jumpattack": return lv(10, 96.0)
	return lv(8, 100.0)


## 受击：伤害先扣贝亚娜 HP 量，打空后解除变身（剩余伤害照常结算）。
func absorb_hit(hit: Dictionary) -> void:
	if pool <= 0.0 or hit.get("blocked", false):
		return
	var d := float(hit.get("dmg", 0))
	var take := minf(d, pool)
	pool -= take
	hit["dmg"] = int(d - take)
	if pool <= 0.0:
		revert()


## 贝亚娜炫纹：向目标发射（普攻第 3 击命中时由职业脚本调用）。
func bell_chaser(target) -> void:
	var o = owner
	var p: DnfPassiveObject = o.spawn_object("po/chaserbellatrix", Vector3(-20, 0, 110), {"life_ms": 1500.0, "pct": 0.0,
		"fixed": lv(11, 92.0), "max_hits": 1, "pierce": false, "motion": "po/animation/chaserbellatrixattack1"})
	if p.info != null:
		p.info.source = "chaserbellatrix"
		p.info.power(0.0, lv(11, 92.0))
	var aim: Vector3 = target.pos + Vector3(0, 0, 60)
	p.vel = (aim - p.pos) / 0.3
	p.on_hit_cb = func(obj, _t, _d):
		obj.vel = Vector3.ZERO
		obj.set_motion("po/animation/chaserbomb")
		obj.life_ms = obj.t_ms + obj.ani.total_ms()
