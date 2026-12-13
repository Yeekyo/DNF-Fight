extends "res://dnf/priest_avenger/avenger_skill.gd"
## 魔化：末日审判者期间的三招（不在 skills.json 里，由 awakening.gd 创建；数值读觉醒技能的 prop，编号见 awakening.gd）：
##   恶魔之爪（demonclaw，C）：attack4（第 2~5 帧循环 = 蓄气，按住 C 保持，最长 CLAW_CHARGE_MS）→ 松开后 attack5
##     （大范围下劈，第 0~4 帧攻击框，atk awakeningattack4），prop(9)%。可强制中断普攻（usable_states 含 ATTACK / DASH_ATTACK）。
##     蓄气中的爪击攻击框不结算伤害（估）；没做：蓄气加成（原版说明没有数值）。
##   恶魔护盾（demonshield，Z）：pandemoniumstart（第 4~5 帧伸手攻击，atk pandemoniumexawakening，估：prop(5)% 同普攻第 1 击）
##     → 第 6 帧保持 = 护盾（按住 Z 最多 SHIELD_MAX_MS，期间霸体、受到的伤害减少 prop(10)%）→ 松开后 pandemoniumend。
##   审判（judgement，←→ + Z）：消耗恶魔能量 prop(11)。抓住身前 GRAB_RANGE 内可抓取的敌人：
##     grab → drag（拖动，DRAG_HITS 段 × prop(15)，atk excution2）→ torn（砸向地面 prop(12)，atk excution3；
##     同时在目标处生成冲击波 prop(13)，范围 prop(14)px，打周围其他人）→ passing（按压 prop(16)，atk excution4）→
##     throw（抛投 prop(17)，atk excution5 推 1250，放开目标）。抓不到：身前暗属性爆炸 prop(18)（atk excution6）。
##     审判各段都是固定伤害（说明里没有 %）。
## 估：动作顺序与各段对应、GRAB_RANGE、DRAG_HITS、护盾持续上限、爆炸位置。

const SHIELD_MAX_MS := 3000.0
const CLAW_CHARGE_MS := 1500.0
const GRAB_RANGE := 130.0
const DRAG_HITS := 3
const HOLD := Vector3(70, 0, 0)
const BLAST_X := 110.0

var demon_skill = null   # awakening.gd
var _t = null
var _drag := 0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]


func trigger_priority() -> int:
	return command_length()


func extra_condition() -> bool:
	if owner.demon == null:
		return false
	if key == "judgement":
		return owner.devil + 0.001 >= demon_skill.prop(11, 90.0)
	return true


func _p(i: int, d: float) -> float:
	return demon_skill.prop(i, d)


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_t = null
	_drag = 0
	match key:
		"demonclaw":
			play("animation/avengerawakening/attack4")
		"demonshield":
			play("animation/avengerawakening/pandemoniumstart")
			set_attack("attackinfo/pandemoniumexawakening", _p(5, 429.0))
		"judgement":
			owner.spend_devil(_p(11, 90.0))
			play("animation/avengerawakening/grab")
			var t = front_enemy(GRAB_RANGE, 50.0)
			if t != null and owner.grab(t):
				_t = t
				owner.hold_target(t, HOLD)
				hit_now(t, _info("attackinfo/excution1", 0.0))
			else:
				phase = 9


func _info(rel: String, fixed: float) -> DnfAttackInfo:
	var a := make_info(rel, 0.0, fixed)
	a.is_grab = _t != null
	a.ignore_super_armor = true
	return a


func on_update(_dt: float) -> void:
	if key == "demonclaw" and phase == 0:
		if owner.ani.index >= 2 and (not owner.inp.is_held(DnfInput.Key.JUMP) or t_ms > CLAW_CHARGE_MS):
			_claw()
		return
	if key == "demonshield" and phase == 1:
		owner.super_armor_ms = maxf(owner.super_armor_ms, 100.0)
		if not owner.inp.is_held(DnfInput.Key.SKILL) or t_ms - float(vars.get("guard_at", 0.0)) > SHIELD_MAX_MS:
			vars["guard"] = false
			phase = 2
			play("animation/avengerawakening/pandemoniumend")
	elif key == "judgement" and _t != null and phase < 5:
		if _t.grabbed_by != owner:
			_t = null
			phase = 5
			play("animation/avengerawakening/passing")
			return
		owner.hold_target(_t, HOLD)


func on_frame(i: int, _f: Dictionary) -> void:
	if key == "demonshield" and phase == 0 and i == 6:
		phase = 1
		vars["guard"] = true
		vars["guard_at"] = t_ms
		owner.cur_atk = null
		owner.ani.paused = true


func on_ani_end() -> void:
	match key:
		"demonclaw":
			if phase == 1:
				finish()
		"demonshield":
			if phase >= 2:
				finish()
		"judgement":
			_judge_next()


func _judge_next() -> void:
	match phase:
		0:
			phase = 1
			_drag_hit()
		1:
			if _drag < DRAG_HITS:
				_drag_hit()
			else:
				phase = 2
				play("animation/avengerawakening/torn")
				if _t != null:
					hit_now(_t, _info("attackinfo/excution3", _p(12, 1073.0)))
					_shockwave(_t)
		2:
			phase = 3
			play("animation/avengerawakening/passing")
			if _t != null:
				hit_now(_t, _info("attackinfo/excution4", _p(16, 644.0)))
		3:
			phase = 4
			play("animation/avengerawakening/throw")
			if _t != null:
				var t = _t
				_t = null
				var a := _info("attackinfo/excution5", _p(17, 2574.0))
				a.is_grab = true
				owner.release_target(t, a)
				owner.on_attack_hit(t, a, 0)
		9:
			phase = 10
			play("animation/avengerawakening/attack5")
			var e := spawn("", Vector3(BLAST_X, 0, 0), {"box": [-90, -40, 0, 180, 80, 160], "life_ms": 120.0, "max_hits": 1})
			e.info = make_info("attackinfo/excution6", 0.0, _p(18, 6500.0))
			e.skill = self
			owner.fx_once({"ani": "character/priest/effect/animation/pandemonium/end/2_magic-whirlwind_dodge.ani"})
		_:
			finish()


func _claw() -> void:
	phase = 1
	play("animation/avengerawakening/attack5")
	set_attack("attackinfo/awakeningattack4", _p(9, 1234.0))


func _drag_hit() -> void:
	_drag += 1
	play("animation/avengerawakening/drag")
	move_forward(120.0)
	if _t != null:
		var a := _info("attackinfo/excution2", _p(15, 215.0))
		a.reaction = "none"
		hit_now(_t, a)


func _shockwave(t) -> void:
	var r := _p(14, 150.0)
	for e in enemies_in(t.pos, r, r * 0.4):
		if e == t:
			continue
		var a := make_info("attackinfo/excution6", 0.0, _p(13, 644.0))
		hit_now(e, a)


func on_end(_interrupted: bool) -> void:
	vars["guard"] = false
	owner.vel.x = 0.0
	if owner.ani != null:
		owner.ani.paused = false
