extends DnfSkill
## 5 鬼斩  指令：↑(按住) + Z    决斗场 Lv25  CD 6s
## 数值：prop(0) = lv(0) 攻击力 554%（暗属性武器魔攻）  prop(1) = lv(1) 固定伤害 44
## ani：animation/hardattack（第 3~6 帧攻击框，第 6、11 帧 [SET FLAG] 65534 = 收招可取消点，未用）
## atk：attackinfo/hardattack（魔法、暗属性、击倒，推 300 浮空 300）
## 未用：hardattackchargeafter（蓄力后的卡赞/萨亚/布雷门追击，是后期版本内容）。


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("hardattack")
	set_attack("hardattack", prop(0, 554.0), prop(1, 44.0))
