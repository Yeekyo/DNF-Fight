extends DnfSkill
## 19 寸拳  指令：←↓→ + Z  决斗场 Lv17，CD 15s
## 数值：prop(0)=lv(1) 增加出拳速度%（17%）→ 动作播放速度 ×1.17
##       prop(1)=lv(0) 拳击攻击力%（644%，说明写“武器物攻”，按物理百分比处理）
##       prop(2)=lv(2) 冲击波攻击力%（424%）
## ani：animation/closepunch（100/200/500/100ms，第 1 帧攻击框很短 → 只打贴身的敌人）
## atk：attackinfo/closepunch（击倒，推 300 / 浮空 200）
## obj：po/closepunchsub（冲击波：第 0 帧 350ms 蓄势，第 3~6 帧大范围攻击框）+ po/attackinfo/closepunchsub。
## atk 的 hit_info 第 3 项 = 500：推测为命中时目标的定身（stuck）时间 ms（估）—— 目标被拳定住 500ms，
## 正好被随后炸开的冲击波（obj 第 0 帧 350ms 后出判定）打中，这是原版“寸拳 + 冲击波”两段都能吃到的原因。
## 冲击波在出拳帧（第 1 帧）生成，不论拳头是否命中（估：原版表现是出拳即在前方炸开冲击波）。


const STUCK_MS := 500.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("closepunch")
	owner.ani.speed *= 1.0 + prop(0, 17.0) / 100.0
	var a := set_attack("closepunch", prop(1, 644.0))
	a.stuck_ms = STUCK_MS


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1:
		spawn("closepunchsub", Vector3(0, 0, 0), {"pct": prop(2, 424.0)})
