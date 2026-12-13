extends "res://dnf/swordman_asura/wave_cast.gd"
## 22 爆炎 · 波动剑  指令：←↓→ + Z    决斗场 Lv17  CD 20s  施放时间 400ms
## 数值：prop(0) = lv(0) 魔法攻击力 200（固定伤害）   prop(1) = lv(1) 爆炸魔法攻击力 399（固定伤害）
## [static data] sd(0) = 450（决斗场）：烈焰波前进距离（估：地下城为 350）
## obj：po/firewavebig（火波动：basic fire-front 7 帧带攻击框、etc fire-back 背层；atk firewavebig 火属性、击退）
##      po/firewavebigsub（爆炸：blast-front / blast-back；atk firewavebigsub 击倒 推 300 浮空 200）
## 行为：挥剑砸地时在身前生成烈焰波向前推进 sd(0) 的距离（每个目标只吃一次），碰到第一个敌人时在其位置爆炸；
##       没碰到则在终点爆炸。挥剑时叠原版刀身火焰 firewavebig-sword-effect。波动眼开启时变异为“波动眼 · 天照”。
## 估：烈焰波速度 SPEED、爆炸是否只触发一次。

const SPEED := 900.0   # 估：px/s（fire-front 490ms 走完 450px）


func _eye_kind() -> String:
	return "claw"


func on_start() -> void:
	super.on_start()
	if _eye == null:
		owner.fx_once({"ani": U.FX + "firewavebig-sword-effect.ani"})


func _release() -> void:
	var dist := sd(0, 450.0)
	var me = self
	var w := spawn("po/firewavebig", Vector3(-30, 0, 0), {
		"pct": 0.0, "fixed": prop(0, 200.0), "vel": Vector3(SPEED, 0, 0), "life_ms": dist / SPEED * 1000.0,
		"max_hits": 1,
		"on_hit": func(o, t, _d): me._explode(o, t.pos),
		"on_end": func(o): me._explode(o, o.pos)})
	w.set_buff_fx("back", {"loop": [{"ani": U.PO + "firewavebig/fire-back.ani", "back": true}]})


func _explode(o, at: Vector3) -> void:
	if o.vars.get("exploded", false):
		return
	o.vars["exploded"] = true
	o.kill()
	var b := U.spawn_at(self, "po/firewavebigsub", Vector3(at.x, at.y, 0), {"pct": 0.0, "fixed": prop(1, 399.0), "max_hits": 1})
	b.set_buff_fx("back", {"loop": [{"ani": U.PO + "firewavebig/blast-back.ani", "back": true}]})
