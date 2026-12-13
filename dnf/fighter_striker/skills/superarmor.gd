extends DnfSkill
## 20 霸体护甲  指令：↑↑ + Space  决斗场 Lv16，CD 38.6s，施放时间 700ms
## 数值：prop(0)=lv(0)×0.001 持续时间（6.843 秒）  prop(1)=lv(1) 增加物防（1814）  prop(2)=lv(2) 增加体力（34）
##       移动速度减少率：level property 写的是类型 0（静态），lv(3)=-5（决斗场等级列），[static data] sd(0)=-10；
##       这里取决斗场列 lv(3)=-5%（估）。
## 效果：持续期间霸体（受击不硬直、不倒地，owner.super_armor_ms）、物防 +prop(1)、移速 ×(1+lv(3)/100)。
## 体力（力量/体力等基础属性）在公平决斗场里已由 fairpvpstat 固定，这里不换算成 HP/防御（见 README）。
## ani：用 chr 的 buff motion（animation/buff，640ms）。


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func on_ani_end() -> void:
	_apply()
	finish()


func _apply() -> void:
	var ms := prop(0, 6.843) * 1000.0
	var def := prop(1, 1814.0)
	var mv := 1.0 + lv(3, -5.0) / 100.0
	if not owner.has_method("add_timer"):
		owner.super_armor_ms = maxf(owner.super_armor_ms, ms)
		return
	# 先登记到期还原（同 key 的旧 buff 会被立即还原 → 重复施放只刷新，不叠加）
	owner.add_timer(ms, _revert.bind(owner, def, mv), "superarmor")
	owner.super_armor_ms = maxf(owner.super_armor_ms, ms)
	owner.add_stat("physical defense", def)
	owner.mods["move_rate"] = float(owner.mods.get("move_rate", 1.0)) * mv


static func _revert(o, def: float, mv: float) -> void:
	o.add_stat("physical defense", -def)
	o.mods["move_rate"] = float(o.mods.get("move_rate", 1.0)) / mv
	o.super_armor_ms = 0.0
