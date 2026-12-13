extends DnfSkill
## 20 回头一击 Western Fire  指令：←→→ + Z   Lv1  CD 8s（[pvp]）  MP 无
## 原版：快速转身向后方施放 [爆头一击]，并强化爆头一击的伤害。
## 数值：prop(0)=lv(0)=120 [爆头一击]攻击力强化比率 % → 子弹威力 = 爆头一击 prop(0) × 1.2
##       （按“强化到 120%”理解；若是“+120%”则 ×2.2，未确认，估）
## 动作：直接 multiheadshotshoot1.ani（省略瞄准），第 1 帧开火。
## 冒烟测试：smoke_prepare 让角色背对木桩，回头射击才能命中。


func on_start() -> void:
	owner.facing = -owner.facing
	play("multiheadshotshoot1")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1:
		var hs = owner.skill("headshot")
		if hs != null:
			hs.fire_headshot(self, prop(0, 120.0) / 100.0)


func smoke_prepare(target) -> void:
	owner.facing = -1 if target.pos.x > owner.pos.x else 1
