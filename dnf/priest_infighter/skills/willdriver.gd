extends "res://dnf/priest_infighter/infighter_skill.gd"
## 13 意念驱动  指令：↑↓ + Space   决斗场 Lv4，CD 15s，MP 1.6
## 数值：prop(0)=sd(3) Buff 领域范围 500px；prop(1)=lv(2) 僵直效果范围 0px（Lv4 没有僵直范围）；prop(2)=sd(0)×0.1 移速 +7.5%；
##       prop(3)=sd(1)×0.1 攻速 +5%；prop(4)=sd(2)×0.1 跳跃力 +10%；prop(5)=lv(0)×0.1 暴击率 +1%；prop(6)=lv(1) 力量 +50；
##       prop(7)=lv(3)×0.1 命中 +0%；prop(8)=lv(4) Lv10 以上增伤（Lv4 为 0）。
## 原版说明：把巨兵插入地面，使一定范围内的敌人僵直，产生巨兵之力；巨兵插在地上时，自身移速、攻速、跳跃力上升，并按技能 Lv 增加力量、暴击率或命中率。
##   俯冲 / 摆动只能在意念驱动已施放的状态下使用。
## 动作：willdriver（插下：第 0~4 帧 570ms，第 5、6 帧各 10000ms 是程序控制的停留，取 200ms 后结束，估）；
##       再次施放 = 拔出巨兵：willdriversecond（跳过第 3 帧 10000ms 的停留）。
## obj po/willdriver（只有 etc motion）：start1/start2（插下光效）→ floor1~5、edge（地面领域，循环）→ remove（拔出）。
## 实现：领域一直存在到再次施放（拔出）为止（原版说明没有持续时间，估）；自己在领域内（半径 = 范围 / 2）时持续获得 buff。
##       拔出不消耗冷却、不受冷却限制。力量按 10 点 ≈ 1% 物攻换算（估）。命中率未实现。

const REFRESH_MS := 300.0
const HOLD_MS := 200.0     # 估
const SPAWN_DX := 45.0     # 估：巨兵插地位置（动作第 5 帧十字架在身前约 45px）

var planted := false
var totem: DnfPassiveObject = null


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH, DnfCharacter.State.ATTACK]


func can_use() -> bool:
	if planted and owner.state in usable_states and owner.mp >= mp_cost():
		return true   # 拔出：不受冷却限制
	return super.can_use()


func start_cooldown(ms := -1.0) -> void:
	if not planted:
		super.start_cooldown(ms)


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["pull"] = planted
	if planted:
		play("willdriversecond")
		_pull()
	else:
		play("willdriver")


func on_frame(i: int, _f: Dictionary) -> void:
	if vars.get("pull", false):
		if i == 3:   # 第 3 帧 10000ms：跳到第 4 帧
			owner.ani.set_frame(4)
		return
	if i == 5 and not vars.has("end_at"):
		vars["end_at"] = t_ms + HOLD_MS
		_plant()


func on_update(_dt: float) -> void:
	if vars.has("end_at") and t_ms >= float(vars["end_at"]):
		finish()


func _plant() -> void:
	planted = true
	var p := spawn("po/willdriver", Vector3(SPAWN_DX, 0, 0), {"motion": "po/animation/willdriver/start1", "life_ms": 1e9})
	p.info = null
	p.fx_once({"ani": "passiveobject/character/priest/animation/willdriver/start2.ani"})
	p.vars["acc"] = REFRESH_MS
	p.vars["floor"] = false
	totem = p
	var me = self
	p.on_update_cb = func(o, dt):
		if not o.vars["floor"] and o.ani.finished:
			o.vars["floor"] = true
			o.set_motion("po/animation/willdriver/floor1")
			o.ani.loop = true
			var layers := [{"ani": "passiveobject/character/priest/animation/willdriver/edge.ani"}]
			for k in range(2, 6):
				layers.append({"ani": "passiveobject/character/priest/animation/willdriver/floor%d.ani" % k})
			o.set_buff_fx("floor", {"loop": layers})
		o.vars["acc"] = float(o.vars["acc"]) + dt
		if float(o.vars["acc"]) >= REFRESH_MS:
			o.vars["acc"] = 0.0
			me._refresh(o)


func _refresh(o) -> void:
	var r := prop(0, 500.0) / 2.0
	var dx: float = (owner.pos.x - o.pos.x) / r
	var dy: float = (owner.pos.y - o.pos.y) / (r * 0.4)
	if dx * dx + dy * dy > 1.0 or owner.state == DnfCharacter.State.DEAD:
		return
	var d := {"move_rate": 1.0 + prop(2, 7.5) / 100.0, "attack_rate": 1.0 + prop(3, 5.0) / 100.0,
		"jump_power_pct": prop(4, 10.0), "crit_pct": prop(5, 1.0), "phys_atk_pct": stat_to_pct(prop(6, 50.0))}
	if prop(8, 0.0) > 0.0:
		d["damage_pct"] = prop(8, 0.0)
	owner.status.add_buff("_willdriver", REFRESH_MS * 2.0, d)
	owner.set_buff_fx("willdriver", {"loop": [{"ani": fx_path("willdriver")}]})
	owner.status.add_timer(REFRESH_MS * 2.0, func(): owner.clear_buff_fx("willdriver"), "willdriver_fx")


func _pull() -> void:
	planted = false
	if totem != null and not totem.dead:
		owner.world.play_fx("passiveobject/character/priest/animation/willdriver/remove.ani", totem.pos, totem.facing)
		totem.kill()
	totem = null
	owner.status.remove_buff("_willdriver")
	owner.clear_buff_fx("willdriver")
