extends "res://dnf/priest_infighter/infighter_skill.gd"
## 77 瞬拳  指令：←→ + Z   决斗场 Lv15，CD 9s，MP 64
## 数值：prop(0)=lv(0) 物理攻击力 256%；prop(1)=lv(1) 追加攻击 56%。原版说明：用风一样的速度把拳头伸向远处攻击敌人。
## ani：sidewind（决斗场版 5 帧 480ms，第 1~3 帧远距离拳）→ sidewindsecond（决斗场版 4 帧 460ms：收拳，第 0~2 帧攻击框，
##      atk sidewindsecond 方向向下、受击方向“背后”——把敌人往回带）。
## 实现：第一拳命中才接收拳的追加攻击（估）；没命中只播收拳动作。光效 character/priest/effect/animation/sidewind/default、attack、second。
## 技巧精通“[瞬拳]范围 +36px”：未实现。

func setup() -> void:
	turn_on_start = true
	enable_cancel()


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["hit"] = false
	play("sidewind")
	set_attack("sidewind", prop(0, 256.0))
	owner.fx_once({"ani": fx_path("sidewind/default")})
	owner.fx_once({"ani": fx_path("sidewind/attack")})


func on_hit(_target, _info: DnfAttackInfo, _dmg: int) -> void:
	vars["hit"] = true


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("sidewindsecond")
		owner.fx_once({"ani": fx_path("sidewind/second")})
		if vars["hit"]:
			set_attack("sidewindsecond", prop(1, 56.0))
		else:
			owner.cur_atk = null
		return
	finish()
