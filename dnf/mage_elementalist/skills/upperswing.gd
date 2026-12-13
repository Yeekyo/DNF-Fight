extends "res://dnf/mage_elementalist/mage_skill.gd"
## 12 天击  指令：Z   决斗场 Lv10，CD 2s
## 数值：prop(0) 物理攻击力 %（lv0=158），prop(1) 固定伤害（lv4=40），prop(2) 出击速度增加率 %（lv1×0.1=10），
##       prop(3) 浮空力比率 %（lv2×0.2857≈142.9）。
## ani：animation/upperswing（第 0 帧 300ms 起手，第 3~4 帧攻击框）；atk：attackinfo/upperswing（down + lift_up，
##      但 .atk 本身没有 [lift up] 数值，原版由程序按浮空力比率给出）。
## 原版：魔杖上挑使敌人浮空；发动时按住 ↑/↓ 会先向一侧滑开再回来攻击。
## 估：BASE_LIFT（浮空力基数）、侧滑速度 SIDE_VY。也可以由龙牙命中后取消派生。

const BASE_LIFT := 230.0  # 估：浮空力基数（× 浮空力比率）
const SIDE_VY := 260.0    # 估：侧滑纵深速度 px/s


func on_start() -> void:
	phase = P_CUSTOM
	var a := play("upperswing")
	a.speed *= 1.0 + prop(2) / 100.0
	var info := set_attack("upperswing", prop(0), prop(1))
	info.lift_up = BASE_LIFT * prop(3, 100.0) / 100.0
	vars["side"] = owner.inp.axis_y()
	owner.vel = Vector3.ZERO


func on_tick(_dt: float) -> void:
	var side: int = vars.get("side", 0)
	if side == 0:
		return
	# 第 0 帧（300ms）前半段滑开、后半段滑回
	if owner.ani.index == 0:
		owner.vel.y = side * SIDE_VY if owner.ani.elapsed_ms() < 150.0 else -side * SIDE_VY
	else:
		owner.vel.y = 0.0


func on_end(interrupted: bool) -> void:
	super.on_end(interrupted)
	owner.vel.y = 0.0
