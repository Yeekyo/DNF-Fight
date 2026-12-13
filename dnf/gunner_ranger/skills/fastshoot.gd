extends DnfSkill
## 11 快速拔枪 Fastest Gun  指令：↑ + X   Lv8  CD 2s（skl 只有通用段）
## 原版：消耗 MP 快速拔枪射击，之后可以像普通攻击一样继续射击。
## 数值（level row [800]）：prop(0)=lv(0)×0.1=80  拔枪速度增加率 %（attack1 播放速度 ×1.8）
## 动作：attack1.ani（第 1 帧开火，第 2 帧是 10000ms 保持帧 → 开火后 HOLD_MS 结束）
## 子弹与普攻平射相同（attack1.atk，左轮击倒），来源记为本技能；结束后回到站立，
## 接着按 X 就是普攻连射（弹夹另算）。
## 估：HOLD_MS。

const HOLD_MS := 120.0   # 估：开火后的收招时间


func on_start() -> void:
	var a: DnfAni = play("attack1")
	a.speed *= 1.0 + prop(0, 80.0) / 100.0
	vars["fired_at"] = -1.0


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1 and float(vars["fired_at"]) < 0.0:
		vars["fired_at"] = t_ms
		var b = owner.shoot_basic(0, "", key)
		b.skill = self


func on_update(_dt: float) -> void:
	if float(vars["fired_at"]) >= 0.0 and t_ms - float(vars["fired_at"]) >= HOLD_MS:
		finish()
