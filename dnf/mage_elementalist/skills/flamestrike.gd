extends "res://dnf/mage_elementalist/mage_skill.gd"
## 57 烈焰冲击  指令：↑↑ + Z   决斗场 Lv19，CD 8s，读条 700ms（火属性，不可蓄气）
## 数值：prop(0) 魔法攻击力 %（lv0=358）；prop(1) 火柱范围比率 %（lv1×1.25=115）；prop(2) 浮空力比率 %（lv2×0.1667≈141.4）。
##       [static data] = [600, 150, 250, 125]（含义未标注）。
## obj：po/flamestrike（[basic motion] 为空；[etc motion] ground-normal（地面裂痕层，无攻击框）
##      + blast-normal（火柱，前 3 帧 240×80×471 攻击框）；atk flamestrike 火属性、down + lift_up 200）。
## 原版：从地底向上喷出火柱把敌人掀起，可以用方向键指定喷出位置。
## 实现：两层同时生成；火柱攻击框按范围比率缩放，浮空力 × 浮空力比率。
## 估：落点 = 前方 sd(1)=150px；按住 → 改为 sd(2)=250px，按住 ← 改为 sd(3)=125px；↑↓ 纵深 ±Y_SHIFT。

const Y_SHIFT := 40.0  # 估


func setup() -> void:
	cast_motion = "throw_2"
	release_frame = 1
	element = "fire"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var dx := sd(1, 150.0)
	var ax: int = owner.inp.axis_x() * owner.facing
	if ax > 0:
		dx = sd(2, 250.0)
	elif ax < 0:
		dx = sd(3, 125.0)
	var off := Vector3(dx, float(owner.inp.axis_y()) * Y_SHIFT, 0)
	spawn("po/flamestrike", off, {"motion": "po/animation/flamestrike/ground-normal"}).info = null
	var p := spawn("po/flamestrike", off, {"motion": "po/animation/flamestrike/blast-normal", "pct": prop(0)})
	p.info.lift_up *= prop(2, 100.0) / 100.0
	scale_obj_boxes(p, prop(1, 100.0) / 100.0)
