extends DnfSkill
## 4 膝撞 Jack-Spike  指令：Z   决斗场 Lv10  CD 2s
## 数值（level row [158, 20, 516, 33]）：
##   prop(0)=lv(1)=20       增加膝撞速度 %（播放速度 ×1.2）
##   prop(1)=lv(2)×0.2857=147.4  浮空力比率 %
##   prop(2)=lv(0)=158      物理攻击力 %    prop(3)=lv(3)=33 固定伤害
## 动作：aerialknee.[pvp].ani（750ms，第 0 帧霸体 = “发动瞬间霸体”，第 1~2 帧攻击框）
## 攻击：aerialknee.atk（[down] 挑起，[lift up] 1600 —— 远超其它 atk 的量级，直接用会把目标打出屏幕，
##       推测程序另有换算；这里用 KNEE_LIFT × 浮空力比率，估）
## 估：KNEE_LIFT、前冲小位移速度。BBQ（aerialgatling）复用本技能的数值。

const KNEE_LIFT := 300.0      # 估：浮空力基准（× prop(1)%）
const STEP_SPEED := 160.0     # 估：膝撞时的前冲速度 px/s


func on_start() -> void:
	start_knee(self)


## 供 BBQ 复用：用 src（膝撞技能）的数值播放膝撞。
func start_knee(user: DnfSkill) -> void:
	var a: DnfAni = owner.play_ani("animation/aerialknee", "attack")
	a.speed *= 1.0 + prop(0) / 100.0
	var info: DnfAttackInfo = owner.set_attack("attackinfo/aerialknee")
	info.power(prop(2), prop(3))
	info.lift_up = KNEE_LIFT * prop(1, 100.0) / 100.0
	info.source = user.key
	owner.vel.x = owner.facing * STEP_SPEED


func on_frame(i: int, _f: Dictionary) -> void:
	if i >= 3:
		owner.vel.x = 0.0


func on_end(_interrupted: bool) -> void:
	owner.vel.x = 0.0
