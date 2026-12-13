extends DnfSkill
## 46 上挑  指令：Z    决斗场 Lv10  CD 2s
## 数值：prop(0)+prop(1) = lv(0)%+lv(3) = 158% + 40（物理）
##       prop(2) = lv(1)×0.2857 浮空力比率 142.9% → 即 lv(1)=500 为浮空力（350 = 100%），直接作为 atk 的 lift_up
## ani：原版没有独立的上挑动作 —— 上挑用第 3 段普攻 attack3（上斩，第 2~3 帧攻击框）（估）；
##      upperslashafter（无攻击框，500ms）是短剑精通追加段，太刀不用。
## atk：attackinfo/upperslash（击倒、lift_up 方向，atk 本身没有浮空力 → 由技能填入）
## 行为：原地上挑把对手挑空，出招到攻击结束有霸体（说明文字“攻击时有霸体判定”）。
## 武器：短剑精通 prop(3) = [上挑]追加物理攻击力 60%（加到本技能攻击力%上，估）。
## 估：SUPER_ARMOR_MS、推力 PUSH。

const SUPER_ARMOR_MS := 250.0   # 估：起手到攻击框结束
const PUSH := 40.0              # 估：atk 无推力，取 attack3 的 40


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("attack3")
	var pct := prop(0, 158.0)
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	if sm != null:
		pct += sm.prop(3, 60.0)
	var a := set_attack("upperslash", pct, lv(3, 40.0))
	a.knock(PUSH, lv(1, 500.0))
	owner.super_armor_ms = SUPER_ARMOR_MS
