extends "res://dnf/priest_crusader/crusader_skill.gd"
## 27 圣光沁盾  指令：←→ + Z   决斗场 Lv25，CD 15s，MP 325，施放 0.5 秒
## 数值：prop(0)=lv(0) 盾 HP 9013；prop(1)=lv(1)×0.001 持续 9.138 秒；prop(2)=lv(2) 魔法攻击力 442（固定）。
## 原版说明：生成圣光沁盾，使敌人受到光属性魔法伤害并挡住敌人的远端攻击；只有我方攻击能通过，不论敌友角色都不能通过；
##           盾移动时碰到角色等障碍物会停下，障碍物消失后继续移动。
## 动作：animation/deflectwall（850ms）。obj po/deflectwall：出现 wall1（第 0~1 帧攻击框，atk deflectwall：光属性魔法、击倒浮空），
##      之后 wall2（十字徽记）+ wall3~5（光幕，循环）+ wall6（影子）；被打 hit；消失 disappear1~6。
## 实现：盾带 HP（可被打掉）、挡敌方投射物、挡敌方角色；生成后向前推进，碰到角色停住。
## 估：[static data] 30 / 80 / 90 / 200 / 400 理解为——生成距离 80px、推进速度 200px/s、最远推进 400px；受击框大小。

const SPAWN_DX := 80.0
const SPEED := 200.0
const MAX_TRAVEL := 400.0
const BODY := [-20, -45, 0, 40, 90, 200]


func setup() -> void:
	turn_on_start = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("deflectwall")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2 and phase == 0:
		phase = 1
		_spawn_wall()


func _spawn_wall() -> void:
	var p := spawn("po/deflectwall", Vector3(SPAWN_DX, 0, 0), {"motion": "po/animation/deflectwall/wall1",
		"life_ms": prop(1, 9.138) * 1000.0, "pct": 0.0, "fixed": prop(2, 442.0), "max_hits": 1,
		"hp": prop(0, 9013.0), "body_box": BODY, "blocks_projectiles": true, "blocks_movement": true})
	p.vars["moved"] = 0.0
	p.vars["stay"] = false
	var me = self
	p.on_update_cb = func(o, dt):
		if not o.vars["stay"] and o.ani.finished:
			o.vars["stay"] = true
			o.set_motion("po/animation/deflectwall/wall5")
			o.ani.loop = true
			o.info = null
			o.set_buff_fx("wall", {"loop": [{"ani": po_fx("deflectwall/wall3")}, {"ani": po_fx("deflectwall/wall4")},
				{"ani": po_fx("deflectwall/wall2")}, {"ani": po_fx("deflectwall/wall6"), "back": true}]})
		var left: float = MAX_TRAVEL - float(o.vars["moved"])
		if left <= 0.0 or me._blocked(o):
			return
		var step := minf(left, SPEED * dt / 1000.0)
		o.pos.x += step * o.facing
		o.vars["moved"] = float(o.vars["moved"]) + step
	p.on_destroyed_cb = func(o):
		o.world.play_fx(po_fx("deflectwall/hit"), o.pos, o.facing)
	p.on_end_cb = func(o):
		for i in 6:
			o.world.play_fx(po_fx("deflectwall/disappear%d" % (i + 1)), o.pos, o.facing)


## 前方紧贴处有角色（敌我都算）：停下。
func _blocked(o) -> bool:
	for c in owner.world.chars:
		if c.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (c.pos.x - o.pos.x) * o.facing
		if dx > 0.0 and dx < 45.0 and absf(c.pos.y - o.pos.y) < 50.0:
			return true
	return false
