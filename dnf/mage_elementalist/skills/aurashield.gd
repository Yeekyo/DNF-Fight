extends "res://dnf/mage_elementalist/mage_skill.gd"
## 37 魔法护盾  指令：↓↑ + Space   决斗场 Lv8，CD 5s，MP 11.47，读条 1s
## 数值：prop(0) 吸收伤害 %（lv0=18）；prop(1) 每 1 点 HP 与 MP 变换比率（lv1×0.01=1.15）。
## ani：chr [buff motion]（buff.ani）。无 atk/obj。
## 原版：开启后受到攻击时，伤害的一定比例改由 MP 扣除。
## 实现：开关式（再次施放关闭，估）；mods.aura_shield_pct / aura_shield_mp 在受击前钩子里结算，MP 不足时自动关闭。
## 不造成伤害，smoke hits=0 正常。
## 特效（character/mage/effect/animation/aurashield）：开启期间 loop1（前）+ loop2（后）循环；吸收伤害时 hit1（前）+ hit2（后）闪一下。
##   原版挂点在程序里，这里抬高 FX_DY 让光环绕身体中部（估）。

const FX_DIR := "character/mage/effect/animation/aurashield/"
const FX_DY := 35.0   # 估


func on_start() -> void:
	begin_buff()


func on_buff() -> void:
	if owner.mods.has("aura_shield_pct"):
		_off()
	else:
		owner.mods["aura_shield_pct"] = prop(0, 18.0)
		owner.mods["aura_shield_mp"] = prop(1, 1.15)
		owner.set_buff_fx("aura_shield", {"loop": [
			{"ani": FX_DIR + "loop1.ani", "dy": FX_DY}, {"ani": FX_DIR + "loop2.ani", "dy": FX_DY, "back": true}]})


func _off() -> void:
	owner.mods.erase("aura_shield_pct")
	owner.mods.erase("aura_shield_mp")
	owner.clear_buff_fx("aura_shield")


func setup() -> void:
	super.setup()
	pre_hit_always = true


func on_owner_pre_hit(hit: Dictionary) -> void:
	var pct := float(owner.mods.get("aura_shield_pct", 0.0))
	var dmg := int(hit["dmg"])
	if pct <= 0.0 or dmg <= 0:
		return
	var absorb := int(dmg * pct / 100.0)
	var cost := absorb * float(owner.mods.get("aura_shield_mp", 1.0))
	if owner.mp >= cost:
		owner.mp -= cost
		hit["dmg"] = dmg - absorb
		owner.fx_once({"ani": FX_DIR + "hit1.ani", "dy": FX_DY})
		owner.fx_once({"ani": FX_DIR + "hit2.ani", "dy": FX_DY, "back": true})
	else:
		_off()  # MP 不足：护盾解除（估）
