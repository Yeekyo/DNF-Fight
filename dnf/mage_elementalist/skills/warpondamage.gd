extends "res://dnf/mage_elementalist/mage_skill.gd"
## 3 替身草人（Phase Shift）  指令：(被攻击或倒地时) Z   决斗场 Lv8，CD 45s
## 数值：prop(0) 瞬移后僵直时间 0.78s；prop(1)~prop(5) 召唤兽 buff（20s，移速/攻速 +20%，力/智 +80，不涉及单挑）；
##       prop(6)~prop(8) 队员 buff（10s，移速/攻速 +8%）。[static data] = [500, 300]。
## obj：po/decoy（稻草人，Decoy.ani 3 帧，atk decoy 只打自己/队友、reaction none，不用于伤害；生成器漏掉，已写入 data_extra.txt）。
## 原版：受击硬直/浮空/倒地时按 Z，在原地留下稻草人替身，自身瞬移脱离连击，瞬移后有短暂僵直。
## 实现：可用状态 HIT/AIR/DOWN；原地放稻草人（DECOY_MS 后消失），自身落地并向后瞬移 sd(1)=300px（估），
##       短暂无敌 INVINCIBLE_MS，之后保持 prop(0) 秒僵直再恢复。
## 估：瞬移距离（sd(1)）、DECOY_MS、INVINCIBLE_MS。
## 无伤害；不能从地面直接释放，smoke 不做搓招测试（强制释放仍可测试结束）。

const DECOY_MS := 1000.0       # 估
const INVINCIBLE_MS := 300.0   # 估


func setup() -> void:
	usable_states = [DnfCharacter.State.HIT, DnfCharacter.State.AIR, DnfCharacter.State.DOWN]


func trigger_priority() -> int:
	return 200


func on_start() -> void:
	phase = P_CUSTOM
	var d := spawn_at("po/decoy", owner.pos, owner.facing, {"life_ms": DECOY_MS})
	d.info = null
	owner.pos.x -= owner.facing * sd(1, 300.0)
	if owner.world:
		owner.pos.x = clampf(owner.pos.x, owner.world.stage_rect.position.x, owner.world.stage_rect.end.x)
	owner.pos.z = 0.0
	owner.vel = Vector3.ZERO
	owner.gravity_scale = 1.0
	owner.air_hits = 0
	owner.down_protect = false
	owner.invincible_ms = maxf(owner.invincible_ms, INVINCIBLE_MS)
	owner.play_motion("waiting", 0, "none", true)


func on_tick(_dt: float) -> void:
	if t_ms >= prop(0, 0.78) * 1000.0:
		finish()


func on_custom_ani_end() -> void:
	pass
