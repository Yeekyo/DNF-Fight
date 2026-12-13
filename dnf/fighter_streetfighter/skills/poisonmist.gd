extends DnfSkill
## 64 死亡毒雾（觉醒，毒王）  指令：(跳跃状态下) ←→ + C    Lv1  CD 140s  MP 500
## 数值：prop(0) = lv(1)×0.001 毒雾持续 10 秒   prop(1) = lv(3)×0.001 中毒时间 1 秒   prop(2) = lv(4) 毒攻击力 27（每秒）
##       prop(3) = lv(0) 毒等级 51   prop(4) = lv(2) 爆炸魔法攻击力 81%
## [static data] [300, 10, 3]：sd(0) 毒雾范围 300px（估为横向半径）；“达到 3/6/9 级更强烈”（决斗场 Lv1，不涉及）
## ani：animation/poisonmist（空中投掷，5 帧 500ms）；效果 poisonmist/throwair、throwland、explosion
## obj：po/poisonmistexplosion（毒囊爆炸：explosion 第 1~4 帧攻击框；atk poisonmistexplosion 魔法）
##      po/poisonmistarea（毒雾领域：[bottom] 层 bottom 动画 1300ms，无攻击信息）
## 行为：空中悬停把毒囊扔向前下方，落地爆炸（魔法 prop(4)），原地留下毒雾领域 prop(0) 秒：
##       领域内的敌人每秒刷新中毒（prop(1) 秒、每秒 prop(2) 伤害、Lv prop(3)）。
## 估：落点距离 THROW_X、下落时间 FALL_MS、领域纵深半径 = 横向 × DEPTH_RATIO；中毒 1 秒短于持续伤害间隔 1 秒，
##     按至少 1 秒施加（否则一次也不结算）。

const U := preload("res://dnf/fighter_streetfighter/sf_util.gd")
const THROW_X := 140.0
const FALL_MS := 300.0
const DEPTH_RATIO := 0.4
const REFRESH_MS := 1000.0


func setup() -> void:
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func extra_condition() -> bool:
	return owner.pos.z > 20.0


func on_start() -> void:
	vars["thrown"] = false
	owner.vel = Vector3(0, 0, 0)
	owner.gravity_scale = 0.0
	play("poisonmist", "cast")
	owner.fx_once({"ani": U.FX + "poisonmist/throwair.ani"})


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 2 and not vars.get("thrown", false):
		vars["thrown"] = true
		var at := Vector3(owner.pos.x + THROW_X * owner.facing, owner.pos.y, 0)
		owner.status.add_timer(FALL_MS, _explode.bind(at))


func on_ani_end() -> void:
	finish()


func on_end(_interrupted: bool) -> void:
	owner.gravity_scale = 1.0


func _explode(at: Vector3) -> void:
	if owner == null or owner.world == null:
		return
	U.spawn_at(self, "po/poisonmistexplosion", at, {"pct": prop(4, 81.0), "max_hits": 1})
	owner.world.play_fx(U.FX + "poisonmist/throwland.ani", at, owner.facing, {"ground": true})
	var me = self
	var a := U.spawn_at(self, "po/poisonmistarea", at, {"life_ms": prop(0, 10.0) * 1000.0,
		"on_update": func(o, dt): me._area(o, dt)})
	a.vars["acc"] = REFRESH_MS


func _area(o, dt: float) -> void:
	if o.ani.finished:
		o.set_motion("po/animation/poisonmist/bottom")
	o.vars["acc"] = float(o.vars.get("acc", 0.0)) + dt
	if o.vars["acc"] < REFRESH_MS:
		return
	o.vars["acc"] = 0.0
	var r := sd(0, 300.0)
	for t in U.enemies_in(owner, o.pos, r, r * DEPTH_RATIO):
		if t.pos.z < 80.0:
			t.apply_status("poison", maxf(prop(1, 1.0) * 1000.0, REFRESH_MS), {"dmg": prop(2, 27.0), "level": prop(3, 51.0)}, owner)
