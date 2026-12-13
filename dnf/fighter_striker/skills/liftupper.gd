extends DnfSkill
## 5 上勾拳  指令：Z  决斗场 Lv10，CD 2s
## 数值：prop(0)=lv(1) 物理攻击力%（158%）  prop(1)=lv(3) 固定值（+40）
##       prop(2)=lv(2)×0.2857 浮空力比率%（147.4%）  prop(3)=lv(0) 发动速度增加率%（9%）
## ani：animation/liftupper（第 0 帧 dt=1 霸体 → “施放的瞬间有霸体判定”，攻击框第 1~5 帧）
## atk：attackinfo/liftupper（down + lift_up 方向，推 130，[lift up]=0 → 浮空力由程序给）
## 估：基础浮空力 200（×浮空力比率）。

const BASE_LIFT := 200.0  # 估


func on_start() -> void:
	play("liftupper")
	owner.ani.speed *= 1.0 + prop(3, 9.0) / 100.0
	var a := set_attack("liftupper", prop(0, 158.0), prop(1, 40.0))
	a.lift_up = BASE_LIFT * prop(2, 147.4) / 100.0
