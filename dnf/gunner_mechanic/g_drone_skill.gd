extends DnfSkill
## 机械师“改装”无人机 G-1 柯洛纳 / G-2 旋雷 / G-3 猛禽公共流程（不设 class_name）。
## 原版：passiveobject g1 / g2 / g3（etc motion 里有 joint / disjoint，挂在机械师身上跟随），行为在 exe 里。
## 同一时间只有一架（改装 = 换型）：施放时撤掉旧的那架；换型奖励：新无人机攻击力 +（旧型技能里写的对应加成%）持续 BONUS_MS（估）。
## 无人机位置：机械师身后肩部（-30, 0, 110）（估），随朝向镜像。持续时间：G-1 用 prop(1)，G-2 / G-3 没有给出，统一 30 秒（估）。

const OFFSET := Vector3(-30.0, 0.0, 110.0)
const DEFAULT_LIFE_MS := 30000.0
const BONUS_MS := 5000.0

var drone_key := ""            # "g1" / "g2" / "g3"
var idle_motion := ""          # 无人机待机动作（po/animation/...）
var _drone: DnfPassiveObject = null


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("throw_2-1", 0, "cast")


func on_ani_end() -> void:
	if _drone == null or not is_instance_valid(_drone) or _drone.dead:
		_launch()
		owner.play_motion("throw_2-2", 0, "cast")
		_drone = owner.get_meta("g_drone") if owner.has_meta("g_drone") else null
		return
	finish()


func _launch() -> void:
	var bonus := 0.0
	var prev = owner.get_meta("g_drone") if owner.has_meta("g_drone") else null
	if prev != null and is_instance_valid(prev) and not prev.dead:
		bonus = float(prev.vars.get("bonus_to", {}).get(drone_key, 0.0))
		prev.kill()
	var p: DnfPassiveObject = owner.spawn_object("po/" + drone_key, Vector3(OFFSET.x, 0, OFFSET.z),
		{"motion": idle_motion, "life_ms": drone_life_ms()})
	p.info = null
	p.vars["skill"] = self
	p.vars["bonus_until"] = owner.world.now_ms + BONUS_MS
	p.vars["bonus_pct"] = bonus
	p.vars["bonus_to"] = bonus_table()
	p.on_update_cb = func(o: DnfPassiveObject, dt: float) -> void:
		var c: DnfCharacter = o.owner_char
		if c == null or not is_instance_valid(c):
			o.kill()
			return
		o.facing = c.facing
		o.pos = c.pos + Vector3(OFFSET.x * c.facing, OFFSET.y, OFFSET.z)
		o.vars["acc"] = float(o.vars.get("acc", 0.0)) + dt
		tick(o, dt)
	owner.set_meta("g_drone", p)
	on_launch(p)


func drone_life_ms() -> float:
	return DEFAULT_LIFE_MS


## 换型奖励表：{"g2": %, "g3": %}（子类按 level_property 填）。
func bonus_table() -> Dictionary:
	return {}


func on_launch(_p: DnfPassiveObject) -> void:
	pass


func tick(_p: DnfPassiveObject, _dt: float) -> void:
	pass


## 无人机当前伤害倍率：召唤物攻击系数 DnfConst.SUMMON_ATK_RATIO（估，无人机伤害由机械师结算，按召唤物折算）× 换型奖励。
func dmg_mul(p: DnfPassiveObject) -> float:
	var bonus := float(p.vars.get("bonus_pct", 0.0)) / 100.0 if owner.world.now_ms < float(p.vars.get("bonus_until", 0.0)) else 0.0
	return DnfConst.SUMMON_ATK_RATIO * (1.0 + bonus)


## 无人机最近的敌人（射程 rx）。
func nearest(p: DnfPassiveObject, rx: float, ry := 80.0):
	var best = null
	var bd := INF
	for t in owner.world.enemies_of(owner):
		if not is_instance_valid(t) or t.hp <= 0.0:
			continue
		var d := absf(t.pos.x - p.pos.x)
		if d <= rx and absf(t.pos.y - p.pos.y) <= ry and d < bd:
			bd = d
			best = t
	return best


## 程序结算一次魔法伤害（无人机的静电 / 雷射）。
func zap(t, pct: float, fixed := 0.0, extra := {}) -> void:
	var info := DnfAttackInfo.new()
	info.attack_type = "magic"
	info.source = key
	info.power_pct = pct
	info.power_fixed = fixed
	if extra.has("reaction"):
		info.reaction = String(extra["reaction"])
	if extra.has("hitstun_ms"):
		info.force_hit_stun_ms = float(extra["hitstun_ms"])
	owner.world.apply_hit(owner, t, info)
