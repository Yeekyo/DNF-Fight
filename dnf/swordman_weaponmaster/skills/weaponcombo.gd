extends DnfSkill
## 67 里·鬼剑术  指令：普攻第 3 段中继续按 X（追加段数随武器：太刀 4、短剑 3、巨剑 2、钝器 3、光剑 3）   Lv1（[pvp] 只改 CD 2s、static data）  MP 1
## 数值：lv(0) = 10（[里·鬼剑术]攻击力增加率 10%，说明文字乱码，按列含义推断）；lv(1)=897、lv(2)=0（Lv10 以上才有的流心等技能加成）
## ani / atk：按武器 weaponcombo<blade|short|heavy|blunt|light><段>（原版每种武器各一套动作和攻击信息）
##      太刀 blade1..4（damage bonus +10/+20/+40/+70%）、短剑 short1..3、巨剑 heavy1..2（第 2 段 +110%）、钝器 blunt1..3、光剑 light1..3
## 光剑：光剑精通 prop(3) = 5% 几率感电 prop(6) = 0.5 秒（命中时）。
## 行为：普攻第 3 段（attack3）出招后再按 X → 接 blade1，之后每段按 X 接下一段，不按则收招。
##       每段威力 = (100 + damage bonus)% × (1 + lv(0)%)（与普攻同口径，估）。
## 估：接续时机 CHAIN_RATIO（与内核普攻相同）。

const VARIANT := {"katana": ["blade", 4], "sswd": ["short", 3], "lswd": ["heavy", 2], "club": ["blunt", 3], "beamswd": ["light", 3]}


func _variant() -> Array:
	return VARIANT.get(owner.weapon_type, VARIANT["katana"])


func setup() -> void:
	usable_states = [DnfCharacter.State.ATTACK]


func trigger_priority() -> int:
	return 100


func want_trigger(inp: DnfInput) -> bool:
	if owner.combo_index != owner.motion_count("attack") - 1:
		return false
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		owner.attack_queued = true
	return owner.attack_queued and owner.ani.progress() >= DnfConst.ATTACK_CHAIN_RATIO


func on_start() -> void:
	owner.attack_queued = false
	_seg(0)


func _seg(i: int) -> void:
	phase = i
	vars["queued"] = false
	var ax: int = owner.inp.axis_x()
	if ax != 0:
		owner.facing = ax
	var rel := "weaponcombo%s%d" % [_variant()[0], i + 1]
	play(rel)
	var a := set_attack(rel)
	a.power((100.0 + a.damage_bonus) * (1.0 + lv(0, 10.0) / 100.0))


func on_update(_dt: float) -> void:
	if owner.inp.pressed(DnfInput.Key.ATTACK) and phase + 1 < int(_variant()[1]):
		owner.inp.consume(DnfInput.Key.ATTACK)
		vars["queued"] = true
	if vars.get("queued", false) and owner.ani.progress() >= DnfConst.ATTACK_CHAIN_RATIO:
		_seg(phase + 1)


func on_hit(t, _info: DnfAttackInfo, _dmg: int) -> void:
	var lm: DnfSkill = owner.mastery("lightswordmastery")
	if lm != null:
		lm.shock(t, lm.prop(3, 5.0), lm.prop(6, 0.5) * 1000.0)


func on_ani_end() -> void:
	finish()
