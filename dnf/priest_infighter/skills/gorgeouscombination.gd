extends "res://dnf/priest_infighter/infighter_skill.gd"
## 31 圣拳连击  指令：→→ + Z   决斗场 Lv25，CD 8s，MP 190
## 数值：prop(0)=lv(3) 发动速度 +25%；prop(1)=lv(0) 刺拳 150%；prop(2)=lv(1) 直拳 188%；prop(3)=lv(2) 摆拳 214%（说明写“%武器物攻”，按物理攻击 % 处理）。
## 原版说明：向前方敌人快速发出刺拳、直拳、摆拳三连击。
## ani：gorgeouscombination（决斗场版，13 帧 1110ms；第 1~2 帧刺拳、5~6 帧直拳、10~11 帧摆拳）；atk gorgeouscombination1/2/3。
## 光效 character/priest/effect/animation/gorgeouscombination/effect。拳技精通：Lv ≥ sd(12)=7 时摆拳命中后追击 prop(4)=24%。
## 技巧精通“[圣拳连击]范围 +45px”：未实现（攻击框原样）。

const SEG := {1: [1, 1], 5: [2, 2], 10: [3, 3]}   # 帧 → [atk 序号, prop 序号]


func setup() -> void:
	turn_on_start = true
	enable_cancel()


func on_start() -> void:
	owner.vel = Vector3.ZERO
	var a := play("gorgeouscombination")
	a.speed *= 1.0 + prop(0, 25.0) / 100.0
	owner.fx_once({"ani": fx_path("gorgeouscombination/effect")})


func on_frame(i: int, _f: Dictionary) -> void:
	if SEG.has(i):
		var s: Array = SEG[i]
		owner.reset_hits()
		set_attack("gorgeouscombination%d" % s[0], prop(s[1], 150.0))
		vars["seg"] = s[0]


func on_hit(target, _info: DnfAttackInfo, _dmg: int) -> void:
	if int(vars.get("seg", 0)) == 3 and not vars.get("follow", false):
		vars["follow"] = true
		cork_follow(target, 4, 12)
