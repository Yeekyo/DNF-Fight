extends DnfSkill
## 18 鬼影步（凭依）  指令：↑↓ + Space    决斗场 Lv11  CD 30s  MP 354
## 数值：prop(0) = lv(0)×0.001 持续 20 秒   prop(1) = lv(1)×0.001 前冲无敌 1 秒   prop(2) = lv(2)×0.1 移动速度 +8.8%
##       prop(3..6) = lv(3..6) 普通攻击第 1~4 击魔法攻击力 59 / 68 / 79 / 88%   prop(7) = lv(7) 前冲攻击魔法攻击力 74%
## [static data] sd(0)=500 / sd(1)=300（用途不明，未用）
## 原版说明：借鬼神之力增加移动速度；前冲的一定时间段内进入无敌状态；普通攻击和前冲攻击转换成暗属性魔法攻击。
## 特效：character/swordman/effect/animation/ghoststep/（appear1/2 出现 → stay1/2 常驻鬼影、ghost3 前冲无敌期间、ghostend 无敌结束、
##       disappear1/2 消失；1 = 鬼影本体，2 = 光，均跟随身体）
## 实现：施放动作 summon2 第 9 帧进入凭依：add_buff("ghoststep") 加移速；每次进入前冲给 prop(1) 秒无敌（on_owner_state）；
##       普攻 / 前冲攻击的转换在职业脚本 swordman_soulbender.gd 的 _set_basic_attack 里按 possessed() 改写攻击信息。
## 鬼影闪（ghoststepslash）只能在凭依的前冲中使用（读 possessed()）。

## 注意：DnfStatus.add_timer 用同一个 key 重新登记时会先立刻执行旧回调，所以总是先登记定时器、再施加效果。
const FX := "character/swordman/effect/animation/ghoststep/"

var _was_dash := false


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["on"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("on", false):
		vars["on"] = true
		_begin()


func _begin() -> void:
	var ms := prop(0, 20.0) * 1000.0
	var me = self
	owner.status.add_timer(ms, func(): me._end(), "ghoststep_end")
	owner.status.add_buff("ghoststep", ms, {"move_rate": 1.0 + prop(2, 8.8) / 100.0})
	owner.set_buff_fx("ghoststep", {
		"start": [{"ani": FX + "appear1.ani"}, {"ani": FX + "appear2.ani"}],
		"loop": [{"ani": FX + "stay1.ani"}, {"ani": FX + "stay2.ani"}],
		"end": [{"ani": FX + "disappear1.ani"}, {"ani": FX + "disappear2.ani"}]})


func _end() -> void:
	owner.clear_buff_fx("ghoststep")
	owner.clear_buff_fx("ghoststep_inv")


func possessed() -> bool:
	return owner.status.has_buff("ghoststep")


## 普攻第 i 段（0 起）/ 前冲攻击（i = -1）的魔法攻击力 %。
func attack_pct(i: int) -> float:
	return prop(7, 74.0) if i < 0 else prop(3 + mini(i, 3), 59.0)


func on_owner_state(state: int, _dt: float) -> void:
	var dash := state == DnfCharacter.State.DASH
	if dash and not _was_dash and possessed():
		var inv := prop(1, 1.0) * 1000.0
		owner.invincible_ms = maxf(owner.invincible_ms, inv)
		var me = self
		owner.status.add_timer(inv, func(): me.owner.clear_buff_fx("ghoststep_inv"), "ghoststep_inv")
		owner.set_buff_fx("ghoststep_inv", {"loop": [{"ani": FX + "ghost3.ani"}], "end": [{"ani": FX + "ghostend.ani"}]})
	_was_dash = dash


func on_ani_end() -> void:
	finish()
