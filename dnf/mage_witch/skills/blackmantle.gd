extends "res://dnf/mage_witch/witch_skill.gd"
## 92 暗影斗篷  →↓ + Z   决斗场 Lv25，CD 9s（暗影夜猫系列）
## 原版：把前方敌人用暗影斗篷缠绕并缩紧，给予无属性魔法伤害并使其失明。
## 数值（level property）：魔法 lv(6)% + lv(0)（158% + 158）；失明几率 lv(1)×0.1%、Lv lv(2)、持续 lv(3)ms、视野 −lv(4)%、
##   命中 −lv(5)%；发动速度 +lv(7)%（技能动作加速）。
## 动作：animation/blackmantle（27 帧 1490ms，第 10~14 帧攻击框 = 斗篷缠绕，blackmantle.atk 无硬直）；命中后缩紧一击
##   blackmantlehit.atk（第 18 帧结算，估）；光效 effect/blackmantle/success_n、cloud（缠绕处）。
## 实现：缠绕命中的敌人束缚到缩紧为止，缩紧时结算伤害并按几率失明（blind：视野 / 命中参数只给 AI 用）。
## 估：缩紧结算帧（第 18 帧）。

const SQUEEZE_FRAME := 18
var _caught: Array = []


func setup() -> void:
	element = "dark"


func on_start() -> void:
	phase = P_CUSTOM
	_caught = []
	owner.vel = Vector3.ZERO
	var a := play("animation/blackmantle")
	a.speed *= 1.0 + lv(7, 12.0) / 100.0
	set_attack("attackinfo/blackmantle", 0.0)
	owner.fx_once({"ani": FX + "blackmantle/success_n.ani"})


func on_hit(target, info: DnfAttackInfo, _dmg: int) -> void:
	if info == owner.cur_atk and not target in _caught:
		_caught.append(target)
		target.apply_status("hold", 800.0, {}, owner)
		owner.world.play_fx(FX + "blackmantle/cloud.ani", target.pos, owner.facing)


func on_frame(i: int, _f: Dictionary) -> void:
	if i != SQUEEZE_FRAME:
		return
	for t in _caught:
		if not is_instance_valid(t) or t.hp <= 0.0:
			continue
		t.status.clear("hold")
		var info := make_info("attackinfo/blackmantlehit", lv(6, 158.0), lv(0, 158.0))
		if owner.world.apply_hit(owner, t, info) > 0:
			try_status(t, lv(1, 248.0) * 0.1, "blind", lv(3, 4000.0), {"level": lv(2, 70.0), "vision": lv(4, 86.0), "hit": lv(5, 13.0)})


func on_ani_end() -> void:
	finish()
