extends "res://dnf/swordman_asura/wave_cast.gd"
## 50 邪光斩  指令：→→ + Z    决斗场 Lv20  CD 8s  施放时间 300ms
## 数值：prop(0) = lv(1) 魔法攻击力 131（每段，固定伤害）   prop(1) = lv(0)×0.3 射程 276px   prop(2) = sd(0)×0.001 多段间隔 0.35 秒
## 修罗邪光斩（51，被动）：按住 Z 蓄气，蓄满 prop(0)=sd(0)×0.001=0.2 秒后变为修罗邪光斩：
##       魔法攻击力 +lv(0)=20%、发射速度和射程 ×sd(2)=150%、范围 sd(1)=120%（估：按比率理解）。
## obj：po/grandwave（basic grandwave1 单帧带攻击框、etc grandwave2 背层；atk grandwave 无属性 推 300 浮空 200）
##      po/grandwavefullcharge（蓄满版，攻击框纵深更大）
## 行为：挥剑后巨大剑气向前推进 prop(1)，期间每 prop(2) 秒对同一目标多段命中。波动眼开启时变异为“波动眼 · 光翼”。
## 估：剑气速度 SPEED、多段上限 MAX_HITS（射程 / 速度 / 间隔推算）。

const SPEED := 300.0
const MAX_HITS := 3

var _charge_ms := 0.0


func _eye_kind() -> String:
	return "wing"


func on_start() -> void:
	_charge_ms = 0.0
	super.on_start()


## 施放时间结束时仍按住 Z 且学了修罗邪光斩：继续保持施放帧蓄气，蓄满或松开即挥剑。
func _on_cast_hold(dt: float) -> bool:
	var c = owner.skill("grandwavecharge")
	if c == null or not owner.inp.is_held(DnfInput.Key.SKILL, owner.facing):
		return false
	_charge_ms += dt
	if _charge_ms == dt:
		owner.fx_once({"ani": U.FX + "grandwaveoncharge1.ani"})
		# oncharge2 是 oncharge1 的叠加发光层（同 13×70ms），两者同时播
		owner.fx_once({"ani": U.FX + "grandwaveoncharge2.ani"})
	return _charge_ms < float(c.sd(0, 200.0))


func _release() -> void:
	var c = owner.skill("grandwavecharge")
	var full: bool = c != null and _charge_ms >= float(c.sd(0, 200.0))
	var rate: float = float(c.sd(2, 150.0)) / 100.0 if full else 1.0
	var bonus: float = (1.0 + float(c.lv(0, 20.0)) / 100.0) if full else 1.0
	var dist: float = prop(1, 276.0) * rate
	var spd: float = SPEED * rate
	var rel := "po/grandwavefullcharge" if full else "po/grandwave"
	var w := spawn(rel, Vector3(30, 0, 0), {
		"pct": 0.0, "fixed": prop(0, 131.0) * bonus, "vel": Vector3(spd, 0, 0), "life_ms": dist / spd * 1000.0,
		"hit_interval_ms": prop(2, 0.35) * 1000.0, "max_hits": MAX_HITS})
	if full:
		var s: float = float(c.sd(1, 120.0)) / 100.0
		owner.scale_object_boxes(w, s, s, s)
	w.set_buff_fx("back", {"loop": [{"ani": U.PO + ("grandwavefullcharge2.ani" if full else "grandwave2.ani"), "back": true}]})
	owner.fx_once({"ani": U.FX + ("grandwavefullcharge1.ani" if full else "grandwave.ani")})
