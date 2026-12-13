extends DnfSkill
## 1 铁山靠  指令：→→ + Z（跑动中也可）  决斗场 Lv10，CD 12s
## 数值：prop(0)=lv(0) 物理攻击力%（238%）
## [static data] [50, 10, 800, -2500]：推测 sd(2)=800 前冲初速 px/s、sd(3)=-2500 减速度 px/s²（估）；sd(0)/sd(1) 含义不明未用。
## ani：animation/shouldercharge（自动用 .[pvp] 版：第 0 帧 dt=1 霸体并持续整个动作），攻击框第 1~3 帧。
## atk：attackinfo/shouldercharge（击倒 down，推 300 / 浮空 270，lift_up 方向）。

var _speed := 0.0


func on_start() -> void:
	play("shouldercharge")
	set_attack("shouldercharge", prop(0, 238.0))
	_speed = sd(2, 800.0)
	move_forward(0.0)


func on_update(dt: float) -> void:
	if owner.ani.index >= 1:  # 估：第 1 帧（出肩）开始冲出
		move_forward(_speed)
		_speed = maxf(0.0, _speed + sd(3, -2500.0) * dt / 1000.0)


func on_end(_i: bool) -> void:
	owner.vel.x = 0.0
