extends DnfSkill
## 48 交叉射击  指令：→→ + Z  决斗场 Lv15，CD 9s，MP 175.1
## skl：“使用便携型弹药筒发射子弹，攻击前方大范围内的所有敌人。”
## 数值（level row [283, 179]，static [600, 100, 50, 1]）：prop(0)=sd3 攻击次数上限 1；prop(1)=lv0 物理攻击力 283%；
##   prop(2)=lv1 敌人僵直时间比率 179%（内核硬直由攻击信息决定，未用）。
## 动作：crossshoot.ani（400ms，第 0 帧开枪音效）；obj crossshoot.obj：bullet2（7 帧，前 5 帧攻击框）为主弹，bullet1 / bullet3 为另外两道
##   散弹的画面（无攻击框），[object destroy condition] 动画结束消失。
## 实现：第 1 帧在枪口生成主弹（sd0=600 px/s 向前飞，估：sd0 为弹速），攻击框纵深放大 3 倍覆盖“交叉”的散弹范围（估），
##   每个敌人最多命中 prop(0) 次；另两道散弹以 ±SPREAD 的纵深速度飞出，只作画面。

const SPREAD := 140.0   # 估：散弹纵深速度 px/s


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("animation/crossshoot")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1 and not vars.get("shot", false):
		vars["shot"] = true
		var v := sd(0, 600.0)
		var b := spawn("crossshoot", owner.MUZZLE, {"pct": prop(1, 283.0), "vel": Vector3(v, 0, 0),
			"max_hits": int(prop(0, 1.0))})
		b.scale_boxes(1.3, 3.0, 1.3, false)
		for k in [[-1, "po/animation/crossshoot/bullet1"], [1, "po/animation/crossshoot/bullet3"]]:
			var e := spawn("crossshoot", owner.MUZZLE, {"vel": Vector3(v, SPREAD * k[0], 0), "motion": k[1]})
			e.info = null


func on_ani_end() -> void:
	finish()
