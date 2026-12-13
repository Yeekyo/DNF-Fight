extends "res://dnf/mage_elementalist/mage_skill.gd"
## 2 魔法秀（Show Time）  指令：↑→ + Space   决斗场 Lv20，CD 40s，读条 1s
## 数值：prop(0) 持续时间 s（lv0×0.001=20）；prop(1) 冷却时间减少率 %（23.4）；prop(2) 施放速度增加率 %（46.8）；
##       prop(3) 蓄气时间上限减少率 %（46.8）。
## ani：chr [buff motion]。[static data] 是受影响的技能 id 列表（2,29,30,37,40,41,175,…，原版只对这些以外/以内的技能生效，未细分）。
## 说明文字“向周围敌人狂乱发射魔法”与 level property 不符，按 level property（自身 buff）实现。
## 实现：限时 mods：cool_rate ×(1-23.4%)、cast_rate ×(1+46.8%)、charge_rate ×(1-46.8%)（mage_skill.gd 使用）。
## 不造成伤害，smoke hits=0 正常。


func on_start() -> void:
	begin_buff()


## 特效：施放时 magicaltempoup1（旋转收缩的光环，2s，帧间插值）+ magicaltempoup2（闪光）；两张图都以原点为中心，
## 按惯例挂在身体中部（FX_DY 估）。
const FX_DY := 45.0


func on_buff() -> void:
	owner.fx_once({"ani": "character/mage/effect/animation/magicaltempoup1.ani", "dy": FX_DY})
	owner.fx_once({"ani": "character/mage/effect/animation/magicaltempoup2.ani", "dy": FX_DY})
	var ms := prop(0, 20.0) * 1000.0
	timed_mod(ms, "cool_rate", 1.0 - prop(1) / 100.0, true)
	timed_mod(ms, "cast_rate", 1.0 + prop(2) / 100.0, true)
	timed_mod(ms, "charge_rate", 1.0 - prop(3) / 100.0, true)
