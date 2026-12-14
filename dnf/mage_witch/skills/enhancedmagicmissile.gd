extends "res://dnf/mage_witch/witch_skill.gd"
## 100 改良魔法星弹  →↓→ + Z   决斗场 Lv15，CD 8s，读条 400ms（光电鳗系列）
## 原版：发射光属性的改良魔法星弹，按几率失败 / 成功 / 大成功。
## 数值（level property）：成功 lv(0)% + lv(1)（165% + 165）；大成功 lv(2)% + lv(3)（182% + 182）；
##   感电几率 lv(4)×0.1%、Lv lv(5)、持续 lv(6)ms、感电攻击力 lv(7)；失败 / 成功 / 大成功率 sd(0~2)×0.1%（20 / 60 / 20）。
## obj：po/enhancedmagicmissile（没有 basic motion，弹头 headnone1~5 / 发光 headglow1~5 / 拖尾 tail1~5 由程序组合；
##   atk enhancedmagicmissile.atk 光属性）；结果光效 enhancedmagicmissile/familiar/<fail|success|great>_n（光电鳗）。
## 实现：失败时光电鳗哑火（fail_n + fail1），不发射；成功 / 大成功发射一颗（大成功用 5 号弹头，更大），命中按几率感电。
## 估：弹速、射程、弹头判定框（弹头动画没有攻击框）、成功 / 大成功选用的弹头编号。

const SPEED := 600.0     # 估
const RANGE := 450.0     # 估
const FAM := "passiveobject/character/mage/animation/enhancedmagicmissile/"


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2
	element = "light"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var res := roll_result()
	var front: Vector3 = owner.pos + Vector3(owner.facing * 40.0, 0, 60)
	owner.world.play_fx(FAM + "familiar/%s_n.ani" % res, front, owner.facing)
	if res == FAIL:
		owner.world.play_fx(FAM + "familiar/fail1.ani", front, owner.facing)
		return
	var n := 5 if res == GREAT else 3
	var pct: float = pick(res, 0.0, lv(0, 165.0), lv(2, 182.0))
	var fixed: float = pick(res, 0.0, lv(1, 165.0), lv(3, 182.0))
	var s := 1.4 if res == GREAT else 1.0
	var me = self
	var p := spawn("po/enhancedmagicmissile", Vector3(40, 0, 60), {
		"motion": "po/animation/enhancedmagicmissile/headnone%d" % n, "vel": Vector3(SPEED, 0, 0),
		"life_ms": RANGE / SPEED * 1000.0, "pct": pct, "fixed": fixed, "pierce": false, "max_hits": 1,
		"box": [-25 * s, -12, -25 * s, 50 * s, 24, 50 * s],
		"on_hit": func(_o, t, d):
			if d > 0:
				me.try_status(t, me.lv(4, 368.0) * 0.1, "lightning", me.lv(6, 3000.0), {"level": me.lv(5, 51.0), "dmg": me.lv(7, 33.0)})})
	p.ani.loop = true
	# 弹头 headnone（主动画）+ headdodge（同帧加色层）+ headglow（发光）+ tail（拖尾，身后）
	p.set_buff_fx("missile", {"loop": [{"ani": FAM + "headdodge%d.ani" % n}, {"ani": FAM + "headglow%d.ani" % n},
		{"ani": FAM + "tail%d.ani" % n, "back": true}]})
