extends DnfSkill
## 46 机械改良
## 原版：持续 prop(0)=20 秒；“每个机器人都增加”：HP 上限 +prop(1)%、力量 / 智力 +prop(2)/prop(3)、移动速度 +prop(4)%
## （level_property 里夹着标题行，数值依次为 持续 / HP% / 力量 / 智力 / 移速%）。力量 / 智力按 10 点 ≈ 1% 攻击力（估）。
## 本实现：施放时场上机器人立即获得加成；持续期间新放出的机器人也获得（robot_skill.gd apply_robotics 读召唤者 meta "robotics"）。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	var ms := prop(0, 20) * 1000.0
	var p := {"ms": ms, "hp_pct": prop(1, 57), "atk_pct": maxf(prop(2, 110), prop(3, 110)) / 10.0, "move_pct": prop(4, 18.2)}
	owner.set_meta("robotics", p)
	owner.status.add_buff("robotics", ms, {})
	for s in owner.world.summons_of(owner):
		if not s.tags.has("robot"):
			continue
		var add: float = s.hp_max * p["hp_pct"] / 100.0
		s.hp_max += add
		s.hp += add
		s.status.add_buff("robotics", ms, {"phys_atk_pct": p["atk_pct"], "mag_atk_pct": p["atk_pct"], "move_rate": 1.0 + p["move_pct"] / 100.0})


func on_ani_end() -> void:
	finish()
