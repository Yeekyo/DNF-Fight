extends DnfSkill
## 2 鬼印珠  指令：←→→ + Z    决斗场 Lv20  CD 5s
## 数值（level property）：prop(0) = lv(1) 鬼印珠魔法攻击力 20%（每段）   prop(1) = lv(0)×0.001 持续 3 秒
##       prop(2) = sd(1)×0.001 多段间隔 0.15 秒   prop(3) = lv(2)×0.1 大小比率 126.7%   prop(4) = lv(7) 爆炸魔法攻击力 40%
##       每 1 个波动印：攻击力 +prop(5)=lv(3)=10%、持续 +prop(6)=lv(4)×0.001=0.3 秒、多段次数 +prop(7)=lv(5)=1 次、
##       大小 +prop(8)=lv(6)×0.1=10%、爆炸攻击力 +prop(9)=lv(8)=20%
## [static data] [250, 150, 10, 120]：sd(0) 鬼印珠速度 px/s（估）、sd(1) 多段间隔 ms、sd(2) 基础多段次数、sd(3) 含义不明
## 通用实现的问题：把 lv(0)=3000（持续 3000ms）当成 3000% 攻击力，木桩上打出 90245。
## ani：animation/reflectguard（10 帧 600ms，第 8 帧 [SET FLAG] 65534 = 发射）；效果动画 reflectguard/start、slash
## obj：po/reflectguardbead（虚无之球 eg-ball 循环、eg-ball-end 消散；atk 暗属性魔法 推 100 浮空 50）
##      po/reflectguardexplosion（中性爆炸）
## 行为：把全部波动印（wavemark.gd）转化为鬼印珠向前缓慢推进，持续期间对同一目标多段命中；持续结束时爆炸。
## 估：鬼印珠发射高度 BEAD_Z、前移 OFFSET_X。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const BEAD_Z := 50.0
const OFFSET_X := 60.0

var _n := 0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["fired"] = false
	var wm = owner.skill("wavemark")
	_n = wm.consume() if wm != null and wm.has_method("consume") else 0
	play("reflectguard", "cast")
	owner.fx_once({"ani": U.FX + "reflectguard/start.ani"})


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 8) and not vars.get("fired", false):
		vars["fired"] = true
		_fire()


func _fire() -> void:
	owner.fx_once({"ani": U.FX + "reflectguard/slash.ani"})
	var n := float(_n)
	var life := (prop(1, 3.0) + prop(6, 0.3) * n) * 1000.0
	var hits := int(sd(2, 10.0) + prop(7, 1.0) * n)
	var me = self
	var bead := spawn("po/reflectguardbead", Vector3(OFFSET_X, 0, BEAD_Z), {
		"pct": prop(0, 20.0) + prop(5, 10.0) * n, "vel": Vector3(sd(0, 250.0), 0, 0), "life_ms": life,
		"hit_interval_ms": prop(2, 0.15) * 1000.0, "max_hits": hits,
		"on_end": func(o): me._explode(o)})
	var s := (prop(3, 126.7) + prop(8, 10.0) * n) / 100.0
	owner.scale_object_boxes(bead, s, s, s)


func _explode(o) -> void:
	if owner == null or owner.world == null:
		return
	var n := float(_n)
	var e := U.spawn_at(self, "po/reflectguardexplosion", o.pos, {"pct": prop(4, 40.0) + prop(9, 20.0) * n, "max_hits": 1})
	var s := (prop(3, 126.7) + prop(8, 10.0) * n) / 100.0
	owner.scale_object_boxes(e, s, s, s)


func on_ani_end() -> void:
	finish()
