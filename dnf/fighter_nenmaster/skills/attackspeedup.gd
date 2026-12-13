extends DnfSkill
## 31 风之气息  指令：↑→ + Space  决斗场 Lv18，CD 30s，MP 30.82，施放 600ms
## 数值：prop(0)=sd1 有效范围 900px  prop(1)=lv1×0.001 持续 20 秒  prop(2)=lv0×0.1 攻击速度 +13.5%
##   prop(3)=lv2×0.1 施放速度 +13.5%；[static data] [300, 900]。
## 原版：给范围内的自己和队友加攻速 / 施放速度。特效 character/fighter/effect/animation/attackspeedupeffect1~3
##   （provocation 图，三张错开 80/70/140ms 的加色闪光，各约 0.6 秒）在施放时播放。
## 实现：1v1 没有队友，只给自己：mods.attack_rate / cast_rate 乘上加成，持续 prop(1) 秒（同 key 计时器，重复施放刷新）。
##   buff motion 施放；三层闪光作一次性特效。

const FX := "character/fighter/effect/animation/attackspeedupeffect%d.ani"
const BUFF_KEY := "nen_attackspeedup"


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	for i in [1, 2, 3]:
		owner.fx_once({"ani": FX % i})
	_apply()


func _apply() -> void:
	var o = owner
	# 先换计时器：同 key 的旧计时器被替换时会执行旧回调（撤销旧加成），再挂新加成
	o.add_timer(prop(1, 20.0) * 1000.0, func(): _revert(o), BUFF_KEY)
	var a := 1.0 + prop(2, 13.5) / 100.0
	var c := 1.0 + prop(3, 13.5) / 100.0
	o.mods[BUFF_KEY] = [a, c]
	o.mods["attack_rate"] = float(o.mods.get("attack_rate", 1.0)) * a
	o.mods["cast_rate"] = float(o.mods.get("cast_rate", 1.0)) * c


static func _revert(o) -> void:
	var v = o.mods.get(BUFF_KEY)
	if not v is Array:
		return
	o.mods["attack_rate"] = float(o.mods.get("attack_rate", 1.0)) / float(v[0])
	o.mods["cast_rate"] = float(o.mods.get("cast_rate", 1.0)) / float(v[1])
	o.mods.erase(BUFF_KEY)


func on_ani_end() -> void:
	finish()
