extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 106 朱雀符  指令：↑→→ + Z   决斗场 Lv15，CD 6.5s，MP 126
## 数值：prop(0)=lv(0) 爆炸攻击力 154% + prop(1)=lv(1) 103；prop(2)=lv(2) 爆炸次数上限 3；sd = [100, 70]。
## obj：po/vermilionbirdtalisman（朱雀符：talisman 9 帧 1750ms）向前飞，碰到敌人就在敌人位置生成
##      po/vermilionbirdtalismanexplosion（通用火焰爆炸，atk vermilionbirdtalismanexplosion 火属性），
##      同一张符最多炸 prop(2) 次（每个敌人一次）；飞完仍没炸过则在末端炸一次。
## 光效：character/priest/effect/animation/vermilionbird/cast0、cast1（施放）。
## 估：飞行速度 FLY_SPEED、碰撞半径、末端是否爆炸。

const FLY_SPEED := 450.0   # 估
const TOUCH := 55.0        # 估


func on_start() -> void:
	begin_throw()
	owner.fx_once({"ani": fx_path("vermilionbird/cast0")})


func on_ani_end() -> void:
	if not throw_ani_end():
		finish()


func on_throw() -> void:
	var p := spawn("po/vermilionbirdtalisman", Vector3(50, 0, 70), {"vel": Vector3(FLY_SPEED, 0, 0), "life_ms": 1750.0})
	p.info = null
	p.vars["done"] = {}
	p.vars["n"] = 0
	var me = self
	p.on_update_cb = func(o, _dt):
		for t in o.world.enemies_of(o.owner_char):
			var id: int = t.get_instance_id()
			if o.vars["done"].has(id) or int(o.vars["n"]) >= int(me.prop(2, 3.0)):
				continue
			if Vector2(o.pos.x - t.pos.x, (o.pos.y - t.pos.y) * 2.0).length() < TOUCH and absf(o.pos.z - t.pos.z - 60.0) < 80.0:
				o.vars["done"][id] = true
				o.vars["n"] = int(o.vars["n"]) + 1
				me._boom(Vector3(t.pos.x, t.pos.y, 0.0))
		if int(o.vars["n"]) >= int(me.prop(2, 3.0)):
			o.kill()
	p.on_end_cb = func(o):
		if int(o.vars["n"]) == 0:
			me._boom(Vector3(o.pos.x, o.pos.y, 0.0))


func _boom(at: Vector3) -> void:
	var e := spawn("po/vermilionbirdtalismanexplosion", Vector3.ZERO, {"pct": prop(0, 154.0), "fixed": prop(1, 103.0), "max_hits": 1})
	e.pos = at
