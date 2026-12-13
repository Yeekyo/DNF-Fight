extends "res://dnf/priest_avenger/avenger_skill.gd"
## 119 魔化：末日审判者（复仇者觉醒）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 200s
## skl：化为恶魔形态进行战斗。魔化后一定时间内无敌，同时无法使用大多数主动技能；恶魔形态下 HP 降为 0 则解除魔化。
##      魔化状态下的新技能：恶魔之爪（C，可强制中断普攻）、恶魔护盾（Z）、审判（←→ + Z）。
## 数值（决斗场 level row 20 列，按说明 19 个占位符）：
##   prop(0) 持续 50 秒；prop(1) HP 增加量 265（估：当作恶魔形态的“HP 量” = 最大 HP 的 265%，打空解除魔化，同贝亚娜）；
##   prop(2) 物防 +2160；prop(3) / prop(4) 攻速 / 移速 +10%；普攻 prop(5) 429% / prop(6) 644% / prop(7) 1340%；前冲 prop(8) 772%；
##   恶魔之爪 prop(9) 1234%；恶魔护盾吸收伤害 prop(10) 90%；
##   审判：恶魔能量消耗 prop(11) 90；砸向地面 prop(12) 1073 + 冲击波 prop(13) 644（范围 prop(14) 150px）；
##         拖动多段 prop(15) 215；按压 prop(16) 644；抛投 prop(17) 2574；无法抓取时暗属性爆炸 prop(18) 6500（审判都是固定伤害）。
## 原版决斗场 [start cool time] 是 600 秒（一局 180 秒内用不出）；本作按其它职业觉醒统一为 90 秒（估）。
## 动作：awakening1（施放）→ awakening2（能量聚集）→ awakening3 → awakening4（变身演出 1120ms，全程无敌）→ 恶魔形态；
##   恶魔形态身体动作 animation/avengerawakening/*（职业脚本 motion() 替换）；结束时 awakeningturnoff。
##   恶魔形态的普攻 = attack1~3（atk awakeningattack1~3）、跑攻 = dashattack（atk awakeningdashattack），都是暗属性魔法。
## 三招在 awakening_move.gd（不在 skills.json 里，这里创建）。
## 估：变身后的无敌时间 INVINCIBLE_MS；三招冷却。

const MOVE := preload("res://dnf/priest_avenger/skills/awakening_move.gd")
const INVINCIBLE_MS := 2000.0
const START_COOL_MS := 90000.0
const JUDGE_CMD := ["(LEFT)", ",", "(RIGHT)", ",", "(SKILL)"]

var claw: DnfSkill
var shield: DnfSkill
var judge: DnfSkill
var pool := 0.0
var _gen := 0
var _dmg_add := 0.0
var _last_tick := -1.0


func setup() -> void:
	data = data.duplicate()
	data["start_cool_ms"] = START_COOL_MS
	claw = _sub("demonclaw", "恶魔之爪", 1000.0, ["(JUMP)"])
	shield = _sub("demonshield", "恶魔护盾", 800.0, ["(SKILL)"])
	judge = _sub("judgement", "审判", 6000.0, JUDGE_CMD)


func _sub(k: String, nm: String, cd_ms: float, cmd: Array) -> DnfSkill:
	var s: DnfSkill = MOVE.new()
	s._init_skill(owner, {"id": -1, "key": k, "level": 1, "command": cmd, "cool_time_ms": cd_ms, "mp": 0.0,
		"type": "[active]", "name": nm})
	s.demon_skill = self
	s.setup()
	return s


func extra_condition() -> bool:
	return owner.demon == null


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.invincible_ms = 5000.0
	play("awakening1", "cast")


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			play("awakening2", "cast")
		1:
			phase = 2
			play("awakening3", "cast")
		2:
			phase = 3
			play("awakening4", "cast")
		_:
			_transform()
			finish()


func on_end(interrupted: bool) -> void:
	if interrupted and owner.demon == null:
		owner.invincible_ms = 0.0


func _transform() -> void:
	var o = owner
	o.demon = self
	pool = o.hp_max * prop(1, 265.0) / 100.0
	o.invincible_ms = INVINCIBLE_MS
	var ms := prop(0, 50.0) * 1000.0
	o.add_stat("physical defense", prop(2, 2160.0))
	o.status.add_buff("buff_avenger_demon", ms, {"attack_rate": 1.0 + prop(3, 10.0) / 100.0,
		"move_rate": 1.0 + prop(4, 10.0) / 100.0})
	var nm = o.skill("nightmare")
	_dmg_add = nm.prop(1, 1.0) if nm != null else 0.0
	o.mods["damage_pct"] = float(o.mods.get("damage_pct", 0.0)) + _dmg_add
	_gen += 1
	var gen := _gen
	o.status.add_timer(ms, func():
		if _gen == gen:
			revert())


## 解除魔化（时间到 / HP 量打空 / 死亡）。
func revert() -> void:
	var o = owner
	if o.demon != self:
		return
	o.demon = null
	_gen += 1
	pool = 0.0
	o.add_stat("physical defense", -prop(2, 2160.0))
	o.status.remove_buff("buff_avenger_demon")
	o.mods["damage_pct"] = float(o.mods.get("damage_pct", 0.0)) - _dmg_add
	if absf(float(o.mods["damage_pct"])) < 0.000001:
		o.mods.erase("damage_pct")
	_dmg_add = 0.0
	if o.state == DnfCharacter.State.SKILL and o.cur_skill is MOVE:
		o.end_skill(o.cur_skill, true)
		o.to_state(DnfCharacter.State.STAY)
	if o.state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]:
		o.play_ani("animation/awakeningturnoff", "none")
		o.status.add_timer(o.ani.total_ms(), func():
			if o.state in [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]:
				o.to_state(DnfCharacter.State.STAY))
	elif o.state in [DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]:
		o.to_state(DnfCharacter.State.STAY)


## 恶魔形态期间的输入：审判（←→ + Z）> 恶魔护盾（Z）> 恶魔之爪（C）；快捷栏 / 其它技能禁用。
func try_demon_skill() -> bool:
	owner.inp.slot_queue.clear()
	var now: float = owner.now_ms()
	var dt := 0.0 if _last_tick < 0.0 else now - _last_tick
	_last_tick = now
	for s in [judge, shield, claw]:
		s.tick_cooldown(dt)   # 这三招不在 skills 表里，冷却在这里推进
	for s in [judge, shield, claw]:
		if s.can_use() and s.want_trigger(owner.inp):
			owner.start_skill(s)
			return true
	return false


## 恶魔形态的普攻 / 跑攻攻击力（%）。
func basic_pct(source: String) -> float:
	match source:
		"attack1": return prop(5, 429.0)
		"attack2": return prop(6, 644.0)
		"attack3": return prop(7, 1340.0)
		"dashattack": return prop(8, 772.0)
	return prop(5, 429.0)


## 受击：恶魔护盾举起时吸收 prop(10)% 伤害；其余伤害先扣恶魔形态的 HP 量，打空解除魔化（剩余伤害照常结算）。
func absorb_hit(hit: Dictionary) -> void:
	if hit.get("blocked", false):
		return
	var d := float(hit.get("dmg", 0))
	if owner.cur_skill == shield and shield.vars.get("guard", false):
		d *= 1.0 - prop(10, 90.0) / 100.0
	var take := minf(d, pool)
	pool -= take
	hit["dmg"] = int(d - take)
	if pool <= 0.0:
		revert()
