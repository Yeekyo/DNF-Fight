extends "res://dnf/priest_infighter/infighter_skill.gd"
## 30 神圣反击  指令：↓↓ + Z   决斗场 Lv8，CD 6s，MP 33
## 数值：prop(0)=lv(0) 物理攻击力 256%；prop(1)=lv(1) 伤害减少比率 22%。
## 原版说明：施放后进入祈祷状态，若此时受到正面攻击，则以向前重击的方式反击。
## ani：holycounterpray（7 帧 2480ms：第 1 帧 2000ms 祈祷，之后收势）→ 反击 holycounterbodyblow（1 帧 400ms 攻击框，atk holycounter：击倒、上挑）。
## 实现：祈祷（第 0~1 帧）中受到正面攻击（非背击、有攻击者）：本次伤害 −22%、不进硬直，立即反击。
##       反击动作霸体（估）。技巧精通 Lv ≥ sd(4)=10（本技能 Lv，决斗场 Lv8 时不生效）：祈祷结束都没被攻击时自主出拳，威力 = 256% × prop(4)=40%。
## 光效 character/priest/effect/animation/holycounter（反击时）。

var _praying := false


func setup() -> void:
	enable_cancel()


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_praying = true
	play("holycounterpray")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 0 and i == 2:
		_praying = false
		if technical_on(4):
			var t = passive("technicalmastery")
			_counter(prop(0, 256.0) * t.prop(4, 40.0) / 100.0)


func on_owner_pre_hit(hit: Dictionary) -> void:
	if not _praying or hit["back"] or hit["attacker"] == null or hit["blocked"]:
		return
	hit["dmg"] = int(float(hit["dmg"]) * (1.0 - prop(1, 22.0) / 100.0))
	var info: DnfAttackInfo = hit["info"].copy()
	info.reaction = "none"
	hit["info"] = info
	_praying = false
	var att = hit["attacker"]
	if att is DnfCharacter or att is Node2D:
		var dx: float = att.pos.x - owner.pos.x
		if dx != 0.0:
			owner.facing = 1 if dx > 0.0 else -1
	_counter(prop(0, 256.0))


func _counter(pct: float) -> void:
	phase = 1
	var a := play("holycounterbodyblow")
	owner.super_armor_ms = maxf(owner.super_armor_ms, a.total_ms())   # 估：反击动作霸体（否则多段攻击的后几下会打断反击）
	set_attack("holycounter", pct)
	owner.fx_once({"ani": fx_path("holycounter")})


func on_ani_end() -> void:
	finish()


func on_end(_interrupted: bool) -> void:
	_praying = false
