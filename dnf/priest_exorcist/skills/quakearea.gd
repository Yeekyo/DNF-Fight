extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 11 落凤锤  指令：↑↓ + Z   决斗场 Lv33，CD 6s，MP 158
## 数值：prop(0)=lv(0) 巨兵直接物理攻击力 160%；prop(1)=lv(2) 冲击波范围 416px；prop(2)=lv(1) 冲击波固定伤害 353。
## ani：animation/quakearea（决斗场版 12 帧；第 4 帧 10000ms 由程序控制——举起图腾等巨兵落下）。
##      第 4、5 帧的攻击框来自图腾武器图层（决斗场版图层缺失时生成器回退普通版），= 巨兵直接打击（atk quakearea）。
## obj：po/quakearea（落地冲击，7 帧 790ms 前 5 帧攻击框，贴地），落在前方 sd(0)=150px，= 冲击波（固定伤害）。
## 实现：身体攻击框打直接伤害 160%；第 4 帧停 HOLD_MS 后生成冲击波物件（固定 353，按冲击波范围放大判定框），
##       再继续播完身体动作。估：HOLD_MS、范围换算（以 obj 原始判定宽度为 100%）。
## 光效：character/priest/effect/animation/quakeareaweapon（巨兵落下的光柱，normal 图第 0、1 帧，160ms）
##       → quakeareacrash（同图第 2~5 帧）/ quakeareadust（落地时）。weapon 在落地前 WEAPON_MS 先播，与 crash 首尾相接。

const HOLD_MS := 250.0     # 估
const BASE_RANGE := 300.0  # 估：obj 原始判定的有效宽度
const WEAPON_MS := 160.0   # quakeareaweapon 总长（2 帧 × 80ms）

var _held := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_held = 0.0
	vars.erase("weapon_fx")
	play("quakearea")
	set_attack("quakearea", prop(0, 160.0))


func on_update(dt: float) -> void:
	if phase == 0 and owner.ani.index == 4:
		_held += dt
		if not vars.get("weapon_fx", false) and _held >= HOLD_MS - WEAPON_MS:
			vars["weapon_fx"] = true
			owner.world.play_fx(fx_path("quakeareaweapon"), _land_at(), owner.facing)
		if _held >= HOLD_MS:
			phase = 1
			var dx := sd(0, 150.0)
			var p := spawn("po/quakearea", Vector3(dx, 0, 0), {"pct": 0.0, "fixed": prop(2, 353.0), "max_hits": 1})
			p.scale_boxes(prop(1, 416.0) / BASE_RANGE, 1.0, 1.0, false)
			var at: Vector3 = _land_at()
			owner.world.play_fx(fx_path("quakeareacrash"), at, owner.facing)
			owner.world.play_fx(fx_path("quakeareadust"), at, owner.facing, {"ground": true})
			owner.ani.set_frame(5)


func _land_at() -> Vector3:
	return owner.pos + Vector3(sd(0, 150.0) * owner.facing, 0, 0)
