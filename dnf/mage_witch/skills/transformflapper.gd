extends "res://dnf/mage_witch/witch_skill.gd"
## 95 变异苍蝇拍  ↑↓ + Z   决斗场 Lv25，CD 8s（暗影夜猫系列）
## 原版：用巨大的变异苍蝇拍向前方拍打，给予暗属性魔法攻击，按几率诅咒；拍死敌人时按几率召唤怪物（决斗场 0%）；
##   有失败 / 成功 / 大成功。
## 数值（level property）：魔法 lv(8)% + lv(0)（209% + 209）；诅咒几率 lv(1)×0.1%、Lv lv(2)、持续 lv(3)ms、力量 / 智力 / 体力 / 精神 −lv(4)；
##   召唤几率 lv(5)×0.1%（决斗场为 0，不做）；失败 / 成功 / 大成功率 sd(0~2)×0.1%（20 / 60 / 20）。
## 动作：地面 animation/transformflapper（11 帧，第 8~10 帧攻击框），大成功用 transformflapperex（更大的拍子）；
##   空中 transformflapperjump / jumpex；atk transformflapper / transformflapperex（暗属性，倒地）。
##   光效 effect/transformflapper/<结果>_n、finish_<结果>_n（拍下时）。
## 估：失败时伤害 50%、不诅咒；大成功诅咒必定生效；属性减少按“攻击力 −lv(4)×0.1%”换算（10 点 ≈ 1%）。

var _res := SUCCESS


func setup() -> void:
	element = "dark"
	usable_states = usable_states + [DnfCharacter.State.JUMP]


func on_start() -> void:
	phase = P_CUSTOM
	_res = roll_result()
	var air: bool = owner.is_airborne()
	var ex := _res == GREAT
	if not air:
		owner.vel = Vector3.ZERO
	play("animation/transformflapper%s%s" % ["jump" if air else "", "ex" if ex else ""])
	var mul: float = pick(_res, 0.5, 1.0, 1.0)
	set_attack("attackinfo/transformflapper%s" % ("ex" if ex else ""), lv(8, 209.0) * mul, lv(0, 209.0) * mul)
	owner.fx_once({"ani": FX + "transformflapper/%s_n.ani" % _res})
	owner.fx_once({"ani": FX + "transformflapper/%s_d.ani" % _res})   # 同帧同位置的加色发光层


func on_frame(i: int, _f: Dictionary) -> void:
	if i == (2 if owner.ani_rel.contains("jump") else 8):
		owner.fx_once({"ani": FX + "transformflapper/finish_%s_n.ani" % _res})
		owner.fx_once({"ani": FX + "transformflapper/finish_%s_d.ani" % _res})


func on_hit(target, _info: DnfAttackInfo, dmg: int) -> void:
	if dmg <= 0 or _res == FAIL:
		return
	var ms := lv(3, 10000.0)
	if _res == GREAT or owner.world.roll(lv(1, 345.0) * 0.1):
		target.apply_status("curse", ms, {"level": lv(2, 74.0)}, owner)
		target.status.add_buff("debuff_flapper_curse", ms, {"phys_atk_pct": -lv(4, 38.0) * 0.1,
			"mag_atk_pct": -lv(4, 38.0) * 0.1}, true)


func on_ani_end() -> void:
	finish()
