extends DnfSkill
## 20 地裂 · 波动剑  指令：↓→ + Z    决斗场 Lv25  CD 4.5s  施放时间 200ms
## 数值：prop(0) = lv(2) 魔法攻击力 102%   prop(1) = lv(0) 固定伤害 51   prop(2) = lv(1) 大小比率 121%
## [static data] sd(0)=350 / sd(1)=100 / sd(2)=-150：推测为剑气位置/前进量（估，未直接使用）
## ani：animation/wave（第 0 帧 10000ms 保持帧 = 施放时间，之后 50ms×7 挥剑砸地，第 7 帧 65534）
## obj：po/normalwave（“普通波动”，data_extra.txt 补入；动画 po/animation/normalwavefire，
##      第 0~2 帧攻击框：前方 11~249px，高 120~143px）
## atk：po/attackinfo/normalwave（魔法、击倒，推 300 浮空 200）
## 行为：施放时间后挥剑，剑砸地瞬间（WAVE_FRAME）在身前生成地裂剑气，判定框按 prop(2) 放大。
## 估：WAVE_FRAME。

const WAVE_FRAME := 3   # 估：剑气出现帧


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("wave", "cast")


func on_update(_dt: float) -> void:
	var cast := float(data.get("casting_time_ms", 200.0))
	if owner.ani.index == 0 and t_ms >= cast:
		owner.ani.set_frame(1)


func on_frame(i: int, _f: Dictionary) -> void:
	if i == WAVE_FRAME:
		var s := prop(2, 121.0) / 100.0
		var p := spawn("po/normalwave", Vector3(0, 0, 0), {"pct": prop(0, 102.0), "fixed": prop(1, 51.0)})
		owner.scale_object_boxes(p, s, s, s)
