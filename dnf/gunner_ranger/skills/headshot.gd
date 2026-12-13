extends DnfSkill
## 5 爆头一击 Head Shot  指令：→→ + Z   决斗场 Lv25  CD 8s
## 数值（level row [421, 29, 244, 47]）：
##   prop(0)=lv(0)=421   物理攻击力 %
##   prop(1)=lv(2)×0.1=24.4  增加暴击率 %（子弹 info.extra.crit_bonus）
##   prop(2)=lv(3)=47    增加穿刺力 %（内核没有穿刺力/护甲概念，子弹直接设为穿透）
## 动作：60 版 pvf 里爆头没有专用 ani，用同一客户端里的瞄准/射击动作
##   multiheadshotready.ani（540ms 瞄准，估：×1.8 速播）→ multiheadshotshoot1.ani（580ms，第 1 帧开火，全程霸体）
## 子弹：upbulletrevolver.obj 的 bulletpistol.ani 攻击框 + attack1.atk（左轮击倒），速度 2200、射程 700（估）、穿透
## 回头一击（20 turningshoot）复用本脚本的 fire_headshot()。

const AIM_SPEED := 1.8        # 估
const SPEED := 2200.0         # 估
const RANGE := 700.0          # 估
const MUZZLE := Vector3(30, 0, 78)  # 估：同普攻枪口


func on_start() -> void:
	var a: DnfAni = play("multiheadshotready")
	a.speed *= AIM_SPEED


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("multiheadshotshoot1")
	else:
		finish()


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 1 and i == 1:
		fire_headshot(self, 1.0)


## user：实际释放的技能（来源 key），mult：威力倍率（回头一击 ×1.2）。
func fire_headshot(user: DnfSkill, mult: float) -> void:
	var b = owner.fire_bullet("po/upbulletrevolver", MUZZLE, Vector3(1, 0, 0), {
		"atk": "attackinfo/attack1", "pct": prop(0, 421.0) * mult, "speed": SPEED, "range": RANGE,
		"pierce": true, "source": user.key,
		"spawn_fx": {"ani": owner.FX + "shooteffect/uppistol.ani", "args": owner.muzzle_args(), "offset": Vector3(75, 0, 118)},
		"hit_fx": {"ani": owner.FX + "headshotup.ani"}})   # 原版爆头火花（headshotgunner，以命中点为中心）
	b.skill = user
	if b.info != null:
		b.info.push_aside = 250.0  # 估：爆头的强力击退
		b.info.extra["crit_bonus"] = prop(1, 24.4)
