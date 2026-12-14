extends DnfSkill
## 72 乱舞 · 千叶花（觉醒被动，req 48）  决斗场 Lv1
## skl 只有 [second growtype maximum level] 第 3 项=30（气功师觉醒“念帝”），散打/武神学不到（散打目录的同名脚本保持不生效）。
## 原版说明：在自身周围生成防御型千叶花，盛开状态下遭受敌人攻击，可以免除自身所受伤害并减少僵直时间，
##   一定时间内增加自身智力、施放速度和移动速度，但千叶花会消失；消失后经一定时间重新盛开。
##   受到中毒、出血等持续性伤害时，千叶花免除伤害的效果无效。
## 数值（[level property]）：prop(0)=lv(1)×0.1 僵直时间减少率%（1.9）  prop(1)=lv(0)×0.001 重新盛开所需时间（73.889 秒）
##   prop(2)=lv(2)×0.001 Buff 持续（12 秒）  prop(3)=lv(3) 增加智力（24）  prop(4)=lv(4)×0.1 施放速度 +%（1.0）
##   prop(5)=lv(5)×0.1 移动速度 +%（1.0）
## 特效（character/fighter/effect/animation/nenshield/，1 = flow-*-b 身后层，2 = flow-*-f 身前层）：
##   盛开 bloom1/2（单帧 80ms）→ 常驻 stay1/2（9×80 循环，半透明）；被打消失 bomb1/2（flow-de 凋谢 9 帧 + 淡出 / flow-de2 3 帧）。
## 实现：pre_hit_always 受击前钩子——盛开时受到攻击：伤害置 0、受击硬直 ×(1−prop(0)%)，加 buff（智力 / 施放 / 移速）prop(2) 秒，
##   千叶花消失（播 bomb），prop(1) 秒后重新盛开。持续伤害走 DnfCharacter.take_dot，不经过受击钩子，自然不触发。
## 估：智力换算魔攻 10 智力 ≈ +1%（同 mage_skill.int_to_matk_pct）；bomb1 画在身后、bomb2 画在身前；
##   霸体 / 浮空 / 倒地中受击同样触发（原版是否区分未知）；硬直减少只作用于地面受击硬直。

const FX := "character/fighter/effect/animation/nenshield/"
const FX_KEY := "nenshield"
const BUFF_KEY := "nenshield"
const TIMER_KEY := "nenshield_bloom"

var bloomed := false


func setup() -> void:
	usable_states = []
	pre_hit_always = true


func apply_passive() -> void:
	_bloom()


func _bloom() -> void:
	bloomed = true
	owner.set_buff_fx(FX_KEY, {
		"start": [{"ani": FX + "bloom1.ani", "back": true}, {"ani": FX + "bloom2.ani"}],
		"loop": [{"ani": FX + "stay1.ani", "back": true}, {"ani": FX + "stay2.ani"}],
		"end": [{"ani": FX + "bomb1.ani", "back": true}, {"ani": FX + "bomb2.ani"}]})


func on_owner_pre_hit(hit: Dictionary) -> void:
	if not bloomed or hit["blocked"] or owner.state == DnfCharacter.State.DEAD:
		return
	bloomed = false
	hit["dmg"] = 0
	var src: DnfAttackInfo = hit["info"]
	var info: DnfAttackInfo = src.copy()
	var hr: float = owner.stat("hit recovery", 10000.0) / 10.0
	var base: float = info.force_hit_stun_ms if info.force_hit_stun_ms >= 0.0 \
		else DnfConst.HITSTUN_BASE_MS * 1000.0 / maxf(100.0, hr)
	info.force_hit_stun_ms = base * (1.0 - prop(0, 1.9) / 100.0)
	hit["info"] = info
	owner.clear_buff_fx(FX_KEY)   # 撤销时播 end（凋谢）
	owner.status.add_buff(BUFF_KEY, prop(2, 12.0) * 1000.0, {
		"mag_atk_pct": prop(3, 24.0) * 0.1,
		"cast_rate": 1.0 + prop(4, 1.0) / 100.0,
		"move_rate": 1.0 + prop(5, 1.0) / 100.0})
	var me = self
	owner.status.add_timer(prop(1, 73.889) * 1000.0, func(): me._bloom(), TIMER_KEY)
