extends DnfSkill
## 9 拔刀斩  指令：←↓→ + Z    决斗场 Lv17  CD 18s（[pvp] 另有开场冷却 start cool time，未实现）
## 数值：prop(0) = lv(0) 拔刀斩武器物理攻击力 477%
##       prop(1..5) = 攻击 5/4/3/2/1 个目标时的攻击力增加率（来自 sd(1..5)，决斗场 1v1 时 sd(5)=0%）
##       太刀追击：太刀精通 prop(4) = 75%（追击时物理攻击力，按本技能攻击力的百分比，估）
##       光剑追击：光剑精通 prop(15) = 55%，追击命中时 prop(16) = 33.3% 几率感电 prop(18) = 5 秒
##       短剑：短剑精通 prop(11) = 剑气攻击力 +10%（两道剑气都加）
## ani：momentaryslash（决斗场用 .[pvp] 版本：第 0 帧 600ms 握刀蓄势，之后出刀；该版本没有攻击框 →
##      伤害由投射物 po/momentaryslashwave 判定）；太刀追加的第二刀 = momentaryslashex（第 0 帧 100000ms 保持帧，
##      第 5 帧 [SET FLAG] 1 出第二道剑气 po/momentaryslashexwave）
## atk：po/attackinfo/momentaryslashwave、po/attackinfo/momentaryslashexwave（击倒）
## 行为：原地大范围拔刀斩（剑气框：前方 -20~246px，纵深 137px），蓄势到出刀结束无敌（估），
##       太刀/光剑追加第二次斩击。
## 估：INVINCIBLE 区间、EX_HOLD_MS（第二刀前的停顿）、剑气存在时间 WAVE_LIFE_MS。

const EX_HOLD_MS := 120.0      # 估：第二刀起手停顿（原 ani 为程序控制的保持帧）
const WAVE_LIFE_MS := 200.0    # 估：剑气判定持续时间
const SLASH_FRAME := 2         # 出刀帧（pvp ani 第 2 帧开始挥刀）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("momentaryslash")
	owner.invincible_ms = 900.0  # 估：蓄势 + 出刀无敌
	phase = 0


func on_frame(i: int, f: Dictionary) -> void:
	if phase == 0 and i == SLASH_FRAME:
		_wave("po/momentaryslashwave", prop(0, 477.0) * (1.0 + sd(5, 0.0) / 100.0))
	elif phase == 1 and f.get("flag", -1) == 1:
		var bm: DnfSkill = owner.mastery("blademastery")
		var lm: DnfSkill = owner.mastery("lightswordmastery")
		var r := bm.prop(4, 75.0) if bm != null else (lm.prop(15, 55.0) if lm != null else 75.0)
		var p := _wave("po/momentaryslashexwave", prop(0, 477.0) * r / 100.0)
		if lm != null:   # 光剑追击：命中时按几率感电
			p.on_hit_cb = func(_o, t, _d): lm.shock(t, lm.prop(16, 33.3), lm.prop(18, 5.0) * 1000.0)


func _wave(rel: String, pct: float) -> DnfPassiveObject:
	var sm: DnfSkill = owner.mastery("shortswordmastery")
	if sm != null:
		pct *= 1.0 + sm.prop(11, 10.0) / 100.0
	return spawn(rel, Vector3.ZERO, {"pct": pct, "life_ms": WAVE_LIFE_MS})


func on_update(_dt: float) -> void:
	if phase == 1 and owner.ani.index == 0 and owner.ani.t_ms >= EX_HOLD_MS:
		owner.ani.set_frame(1)


func on_ani_end() -> void:
	if phase == 0 and (owner.mastery("blademastery") != null or owner.mastery("lightswordmastery") != null):
		phase = 1
		play("momentaryslashex")
		owner.invincible_ms = 500.0  # 估
		return
	finish()
