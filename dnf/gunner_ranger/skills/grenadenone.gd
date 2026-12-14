extends DnfSkill
## 56 G-14 手雷 Hand Grenade  指令：→↑ + Z   决斗场 Lv25  CD 5s  施放时间 500ms（= 填装手雷）
## 数值（level row [170, 260]，static data [3, 90, 400, 500, ...]）：
##   prop(0)=lv(1)=260  爆炸范围（直接用爆炸 ani 的攻击框，约 300×80~120）
##   prop(1)=lv(0)=170  攻击力（无属性魔法，固定伤害）
##   prop(2)=sd(0)=3    未出现在说明文字里（估：同时可持有手雷数），未使用
## 动作：throw1.ani（70ms 举起）保持到施放时间结束 → throw2.ani（280ms，第 2 帧出手）
## 投射物：grenadenone.obj（飞行中 grenadefly.atk 为 [none]，这里飞行时不结算伤害），抛物线飞行（估：初速 300/0/220，重力 1），
##         飞行中手雷的攻击框碰到敌人或落地时爆炸（估：碰到敌人即爆），切换为 grenadenonebombfloordodge.[pvp].ani（前 4 帧有攻击框）+ GrenadeNone.atk（[pvp] 浮 350，[down]）。
## 估：投掷初速、出手位置。

const THROW_VEL := Vector3(300, 0, 220)   # 估：较平的抛物线
const BOMB_ANI := "po/animation/grenadenonebombfloordodge"


func on_start() -> void:
	play("throw1", "cast")
	owner.ani.paused = true


func on_update(_dt: float) -> void:
	var cast := 500.0 if data.get("casting_time_ms") == null else float(data["casting_time_ms"])
	if phase == 0 and t_ms >= cast / maxf(0.1, owner.rate("cast")):
		phase = 1
		play("throw2")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 2:
		var g = spawn("grenadenone", Vector3(25, 0, 80), {"vel": THROW_VEL, "gravity": 1.0, "life_ms": 3000.0,
			"on_update": _grenade_update})
		g.vars["armed"] = g.info
		g.info = null


func on_ani_end() -> void:
	if phase == 1:
		finish()


func _grenade_update(o, _dt: float) -> void:
	if o.vars.get("exploded", false):
		return
	var touched := false
	var boxes := DnfBox.list_to_world(o.ani.atk_boxes(), o.pos, o.facing)
	for e in o.world.enemies_of(o):
		if not e.is_invincible() and DnfBox.any_overlap(boxes, e.world_dmg_boxes()):
			touched = true
	if not touched and (o.pos.z > 0.0 or o.t_ms < 50.0):
		return
	o.vars["exploded"] = true
	o.gravity = 0.0
	o.vel = Vector3.ZERO
	o.pos.z = 0.0
	o.ani = DnfAni.new(DnfData.ani(o.cid, BOMB_ANI), BOMB_ANI)
	o.life_ms = o.t_ms + o.ani.total_ms()
	var info := DnfAttackInfo.from_file(o.cid, "po/attackinfo/grenadenone")
	info.power(0.0, prop(1, 170.0))
	info.source = key
	o.info = info
	# 原版 [etc motion] BombFloorDodge 与 BombFloorNormal 成对：dodge 层带判定，normal 层是爆炸本体画面（同 grenade_base.gd）
	o.world.play_fx("passiveobject/character/gunner/animation/grenadenonebombfloornormal.ani", o.pos, o.facing)
