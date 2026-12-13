extends DnfSkill
## 弹药专家属性手雷共用（G35L 感电手雷 / G-18C 冰冻手雷，不设 class_name）：投掷流程同漫游枪手 G-14（grenadenone.gd）——
## throw1（举起，停到施放时间结束）→ throw2（第 2 帧出手），手雷抛物线飞行（估：初速 300/0/220，重力 1），
## 碰到敌人或落地即爆炸：换成原版 [etc motion] 的地面爆炸 dodge 动作（带攻击框，[pvp] 版优先）+ [etc attack info] 爆炸攻击信息，
## 同时在原地播 normal 层（本体画面）。爆炸范围按技能“爆炸范围”÷ BASE_RANGE（估：爆炸框基准宽 300）放大。

const THROW_VEL := Vector3(300, 0, 220)
const BASE_RANGE := 300.0

var obj_rel := ""
var bomb_ani := ""
var bomb_normal := ""
var bomb_atk := ""


func bomb_fixed() -> float:
	return prop(1, 200.0)


func bomb_range() -> float:
	return prop(0, 300.0)


func on_bomb_hit(_target) -> void:
	pass


func on_start() -> void:
	play("throw1", "cast")
	owner.ani.paused = true


func on_update(_dt: float) -> void:
	var cast := 500.0 if data.get("casting_time_ms") == null else float(data["casting_time_ms"])
	if phase == 0 and t_ms >= cast / maxf(0.1, owner.rate("cast")):
		phase = 1
		play("throw2")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 2 and not vars.get("thrown", false):
		vars["thrown"] = true
		var g := spawn(obj_rel, Vector3(25, 0, 80), {"vel": THROW_VEL, "gravity": 1.0, "life_ms": 3000.0,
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
	o.ani = DnfAni.new(DnfData.ani(o.cid, bomb_ani), bomb_ani)
	o.life_ms = o.t_ms + o.ani.total_ms()
	var info := DnfAttackInfo.from_file(o.cid, bomb_atk)
	info.power(0.0, bomb_fixed())
	info.source = key
	o.info = info
	var s := bomb_range() / BASE_RANGE
	o.scale_boxes(s, s, 1.0)
	if bomb_normal != "":
		o.world.play_fx("passiveobject/character/gunner/" + bomb_normal.trim_prefix("po/") + ".ani", o.pos, o.facing)
	var me = self
	o.on_hit_cb = func(_o, t, _d): me.on_bomb_hit(t)
