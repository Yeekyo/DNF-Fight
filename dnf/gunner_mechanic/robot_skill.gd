extends DnfSkill
## 机械师机器人公共流程（不设 class_name；技能脚本 extends 本文件）。机器人 = 召唤体（DnfSummon，monster/gunner/robot/*.mob），
## 爆炸 / 子弹是原版 passiveobject（ez8explosion、exsviperbullet…，由召唤者生成，伤害按机械师面板结算）。
## 施放动作：setrobot（throw_4-1 / 4-2，原版放置机器人的动作）；指令类（机械引爆）用 command（throw_2-1 / 2-2）。
## 机械改良（robotics）生效期间新放出的机器人同样吃加成（apply_robotics）。

const SPAWN_DX := 60.0      # 估：机器人出现在身前多远
const HP_RATIO := 0.25      # 估：机器人 HP = 机械师 HP 上限 × 本值 × .mob HP MAX%

var mob_key := ""
var map_cap := 3            # 估：同类机器人同时存在上限
var cast_motions := ["throw_4-1", "throw_4-2"]
var _phase := 0


func on_start() -> void:
	_phase = 0
	owner.vel = Vector3.ZERO
	owner.play_motion(cast_motions[0], 0, "cast")


func on_ani_end() -> void:
	if _phase == 0:
		_phase = 1
		on_release()
		owner.play_motion(cast_motions[1], 0, "cast")
	else:
		finish()


## 出手：默认放一台机器人。
func on_release() -> void:
	place_robot()


func place_robot() -> DnfSummon:
	var at: Vector3 = owner.pos + Vector3(owner.facing * SPAWN_DX, 0.0, 0.0)
	at.z = 0.0
	var s := DnfSummon.spawn(owner.world, mob_key, owner, at, spawn_opts())
	s.tags["robot"] = true
	s.tags["skill"] = key
	on_spawned(s)
	apply_robotics(s)
	var mine: Array = owner.world.summons_of(owner, mob_key)
	while mine.size() > map_cap:
		var old: DnfSummon = mine.pop_front()
		_explode_or_expire(old)
	return s


func spawn_opts() -> Dictionary:
	return {"life_ms": prop(1, 10.0) * 1000.0, "hp_ratio": HP_RATIO, "level": int(prop(0, owner.level)), "attacks": attacks(),
		"atk_ratio": DnfConst.ROBOT_ATK_RATIO}


func attacks() -> Array:
	return []


func on_spawned(_s: DnfSummon) -> void:
	pass


## 机械改良：buff 期间机器人 HP +x%、攻击 / 移速提升（robotics.gd 写进召唤者的 status buff 参数）。
func apply_robotics(s: DnfSummon) -> void:
	if not owner.status.has_buff("robotics"):
		return
	var p: Dictionary = owner.get_meta("robotics", {})
	var add: float = s.hp_max * float(p.get("hp_pct", 0.0)) / 100.0
	s.hp_max += add
	s.hp += add
	s.status.add_buff("robotics", float(p.get("ms", 20000.0)), {"phys_atk_pct": float(p.get("atk_pct", 0.0)),
		"mag_atk_pct": float(p.get("atk_pct", 0.0)), "move_rate": 1.0 + float(p.get("move_pct", 0.0)) / 100.0})


## 在机器人位置由机械师生成原版物件（爆炸 / 子弹）；facing 跟机器人。
## 伤害由机械师结算，按机器人折算：pct / fixed × DnfConst.ROBOT_ATK_RATIO（估，见 dnf_const.gd）。
static func spawn_from(robot: DnfSummon, rel: String, params := {}, dz := 0.0) -> DnfPassiveObject:
	var o: DnfCharacter = robot.owner_char
	if o == null or not is_instance_valid(o):
		return null
	params = params.duplicate()
	for k in ["pct", "fixed"]:
		if params.has(k):
			params[k] = float(params[k]) * DnfConst.ROBOT_ATK_RATIO
	var off := Vector3((robot.pos.x - o.pos.x) * o.facing, robot.pos.y - o.pos.y, robot.pos.z + dz)
	var p: DnfPassiveObject = o.spawn_object(rel, off, params)
	if p != null and p.facing != robot.facing:
		p.facing = robot.facing
		p.vel.x = absf(p.vel.x) * robot.facing
	return p


## 机器人自爆：有 extra.explode（各机器人技能写入）就调用，否则直接消失。
static func _explode_or_expire(s: DnfSummon) -> void:
	var cb = s.extra.get("explode")
	if cb is Callable and cb.is_valid():
		cb.call()
	else:
		s.expire(false)
