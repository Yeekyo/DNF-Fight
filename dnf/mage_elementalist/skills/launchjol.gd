extends "res://dnf/mage_elementalist/mage_skill.gd"
## 15 杰克爆弹  指令：↓→ + Z   决斗场 Lv25，CD 1s，读条 500ms（蓄气型，火属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 爆弹大小 150.5~180.6%；prop(2)~prop(3) 射程 431.6~647.2px；
##       prop(4)/prop(5) 魔法攻击力 151% + 38；prop(6)/prop(7) 满蓄气 302% + 75；prop(8)~prop(9) 爆炸大小 125.3~137.8%；
##       蓄气时间上限 = sd(1)×0.001 = 0.6s（level property 第 10 项指向 [static data][1]）。
## obj：po/launchjol（飞行动画 launchjolmove，攻击框只用来判断碰撞，atk launchjol.atk reaction=none 不造成伤害）
##      → 碰到敌人或飞完射程爆炸：po/launchjolfireexplosion（common FireExplosion.ani + atk fireexplosion，承担技能伤害）。
##      这两个 obj 生成器名字匹配不到，已写入 data_extra.txt。
## 空中施放（被动 launchjolonjump）：跳跃中可用，不读条不蓄气，爆弹以 -35° 斜向下飞，施放者向后上方后坐（static data 估）。
## 估：SPEED、发射高度、爆弹大小只缩放碰撞框。

const SPEED := 480.0  # 估：px/s
const H := 45.0       # 估：发射高度


func setup() -> void:
	cast_motion = "throw_1"
	release_frame = 2
	charge_max_ms = sd(1, 600.0)
	element = "fire"
	if owner.mods.get("launchjol_on_jump", false) or owner.has_skill("launchjolonjump"):
		usable_states.append(DnfCharacter.State.JUMP)


func on_start() -> void:
	if owner.is_airborne():
		# 空中：直接释放，不可蓄气
		phase = P_RELEASE
		charge = 0.0
		_released = false
		owner.play_motion(cast_motion + "-2", 0, "cast")
		if owner.ani.index >= release_frame:
			_do_release()
		return
	begin_cast()


func on_release() -> void:
	var size := by_charge(prop(0, 150.0), prop(1, 180.0)) / 100.0
	var rng := by_charge(prop(2, 430.0), prop(3, 650.0))
	var v := Vector3(SPEED, 0, 0)
	var air: bool = owner.is_airborne()
	if air:
		var js = owner.skill("launchjolonjump")
		var ang := deg_to_rad(js.sd(3, -35.0) if js else -35.0)
		v = Vector3(cos(ang), 0, sin(ang)) * SPEED
		owner.vel = Vector3(-owner.facing * (js.sd(1, 130.0) if js else 130.0), owner.vel.y, (js.sd(2, 100.0) if js else 100.0))
	var me = self
	var box := [-15.0 * size, -10.0 * size, -15.0 * size, 30.0 * size, 20.0 * size, 30.0 * size]
	var p := spawn("po/launchjol", Vector3(30, 0, H if not air else 20), {
		"motion": "po/animation/launchjolmove", "vel": v, "life_ms": rng / SPEED * 1000.0,
		"on_update": func(o, _dt):
			if o.pos.z <= 0.0 and o.vel.z < 0.0:
				o.pos.z = 0.0
				o.kill()
			elif me.touching(o.pos, o.facing, box) != null:
				o.kill(),
		"on_end": func(o): me._explode(o.pos),
	})
	p.info = null  # 爆弹本体不造成伤害（launchjol.atk reaction=none），只用于碰撞


func _explode(at: Vector3) -> void:
	var p := spawn_at("po/launchjolfireexplosion", at, owner.facing, {
		"pct": by_charge(prop(4), prop(6)), "fixed": by_charge(prop(5), prop(7))})
	scale_obj_boxes(p, by_charge(prop(8, 125.0), prop(9, 138.0)) / 100.0)


func on_landed() -> void:
	owner.vel.x = 0.0
