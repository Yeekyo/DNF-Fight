extends DnfSkill
## 77 月光斩  指令：↑→ + Z    决斗场 Lv20  CD 5s  MP 62
## 数值：prop(0) = lv(0) 月形斩击魔法攻击力 145% + prop(1) = lv(3) 14（固定）
##       prop(2) = lv(1) 单手上斩 174% + prop(3) = lv(4) 17     prop(4) = lv(2) 双手上斩 188% + prop(5) = lv(5) 19
## ani：moonlightslash1（.[pvp] 5 帧，第 2~3 帧月形斩击）→ moonlightslash2（单手上斩，第 0~1 帧）
##      → moonlightslashfull（双手上斩，第 1~5 帧；只在学了被动 80 满月斩时追加，原版说明）
## atk：attackinfo/moonlightslash1（暗属性魔法，浮空 300）、moonlightslash2 / moonlightslashfull（击倒）
## 特效：character/swordman/effect/animation/moonlightslash1 / 2 / full（+ _ds 加色层），程序在各段动作开始时叠加，
##       原图按身体时间轴绘制，这里用 fx_once 在每段开始时播放（跟随身体）。
## 估：各段之间不需要追加输入（原版为一键连出）。

const FX := "character/swordman/effect/animation/"
const STAGES := [["moonlightslash1", "attackinfo/moonlightslash1", 0, ["moonlightslash1", "moonlightslash1_ds"]],
	["moonlightslash2", "attackinfo/moonlightslash2", 2, ["moonlightslash2", "moonlightslash2_ds"]],
	["moonlightslashfull", "attackinfo/moonlightslashfull", 4, ["moonlightslashfull"]]]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	_stage()


func _stage() -> void:
	var st: Array = STAGES[phase]
	play(st[0])
	set_attack(st[1], prop(st[2], 145.0), prop(st[2] + 1, 0.0))
	for f in st[3]:
		owner.fx_once({"ani": FX + f + ".ani"})


func on_ani_end() -> void:
	phase += 1
	if phase == 2 and not owner.has_skill("moonlightslashfull"):
		phase = 3
	if phase >= STAGES.size():
		finish()
		return
	_stage()
