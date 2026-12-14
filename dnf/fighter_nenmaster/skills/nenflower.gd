extends DnfSkill
## 67 千莲怒放（气功师一次觉醒“念帝”的觉醒技）  指令：↑↑↓↓ + Z  决斗场 Lv1，CD 145s，MP 900
## 数值：prop(0)=sd2×0.001 念花持续 10 秒  prop(1)=lv0 念花 Lv50
##   成长所需伤害 prop(2..4)=lv1×0.3 / ×0.6 / ×1.0 = 1854 / 3708 / 6180
##   各阶段魔法攻击力 prop(5..7)=lv2×0.4 / ×0.7 / ×1.0 = 130 / 228 / 326%
##   各阶段攻击范围 prop(8..10)=lv3×0.6 / ×0.8 / ×1.0 = 438 / 584 / 730px
## 原版：施放后在原地种下念花；之后 10 秒内自己造成的伤害让念花成长（3 个阶段），时间到念花怒放，
##   按阶段的威力和范围爆炸（passiveobject/character/fighter/nenflowerblast.obj：blast 单帧 400ms，攻击框 408×40×500，
##   光属性魔法、击倒，推 200 浮空 200；[etc motion] ground 地面花、line 光线、flash 闪光）。
## 实现：animation/nenflower（7×100ms）施放，结束时在脚下种花（ground 贴地 + flash 循环作为持续特效），
##   监听自己的 hit_landed 累计伤害（念花自身的伤害不计）；10 秒到按当前阶段生成 nenflowerblast，攻击框按范围 / 730 放大；
##   一点没成长时按第 1 阶段（估）。
## 估：未成长时的威力、花的位置（施放点）、光线 line 只在怒放时播放。

const FX := "passiveobject/character/fighter/animation/nenflower/"

var _dealt := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("nenflower")


func on_ani_end() -> void:
	_plant()
	finish()


func _plant() -> void:
	var o = owner
	var at: Vector3 = o.pos
	_dealt = 0.0
	var marker := spawn("nenflowerblast", Vector3.ZERO, {"motion": "po/animation/nenflower/ground", "life_ms": prop(0, 10.0) * 1000.0,
		"pierce": true})
	marker.info = null   # 种下的花只是标记，不造成伤害
	marker.pos = at
	marker.set_buff_fx("flower", {"loop": [{"ani": FX + "flash.ani", "dy": 40.0}]})
	var cb := func(_t, info, dmg):
		if info != null and info.source != key:
			_dealt += float(dmg)
	o.hit_landed.connect(cb)
	o.add_timer(prop(0, 10.0) * 1000.0, func():
		if o.hit_landed.is_connected(cb):
			o.hit_landed.disconnect(cb)
		_bloom(at), "nen_flower")


func _bloom(at: Vector3) -> void:
	var stage := 1
	if _dealt >= prop(4, 6180.0):
		stage = 3
	elif _dealt >= prop(3, 3708.0):
		stage = 2
	var pct := prop(4 + stage, [130.0, 228.0, 326.0][stage - 1])
	var rng := prop(7 + stage, [438.0, 584.0, 730.0][stage - 1])
	var p := spawn("nenflowerblast", Vector3.ZERO, {"pct": pct, "max_hits": 1})
	p.pos = at
	p.mirror_main = true   # blast 图只有左半张（右缘正好在原点，×2 后宽 208 ≈ 攻击框 408 的一半），右半由镜像补上
	owner.scale_object_boxes(p, rng / 730.0, 1.0, 1.0)
	if owner.world != null:
		# 光线 line 与上方延伸段 linetile 成对（etc motion），图同样只有左半张：两个朝向各播一次拼成整张
		for face in [1, -1]:
			owner.world.play_fx(FX + "line.ani", at, face, {"ground": true})
			owner.world.play_fx(FX + "linetile.ani", at, face, {"ground": true})
