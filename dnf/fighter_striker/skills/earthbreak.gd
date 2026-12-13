extends DnfSkill
## 86 金刚碎  指令：→↑ + Z  决斗场 Lv30，CD 8s
## 数值：prop(0)=lv(0) 拳击物理攻击力%（198%）  prop(1)=lv(1) 冲击波物理攻击力（198，类型 -2 = 固定伤害）
##       prop(2)=lv(2) 范围增加比率%（124%）  prop(3)=lv(3)×0.4 浮空力比率%（164.4%）  prop(4)=lv(4)×0.001 施放后的僵直时间（0.385 秒）
## [static data] [150, 100, 50]：含义不明（未用）。小跳前进距离 HOP_DX 为估值。
## ani：animation/earthbreak（80/250/210/40/100ms，没有攻击框 —— 伤害全部来自 obj）：
##      第 1~2 帧向前小跳（460ms 落地），第 3 帧拳砸地面。
## obj：po/earthbreakin（拳击点，.[pvp] 动画第 0~1 帧攻击框，attackinfo 击倒）威力 prop(0)%；
##      po/earthbreakout（地面冲击波，.[pvp] 动画第 0 帧大范围贴地攻击框）固定伤害 prop(1)，浮空力 = BASE_LIFT × prop(3)%。
## 范围增加比率未还原（obj 的攻击框来自动画数据）。施放后僵直：砸地动作结束后再保持 prop(4) 秒。

const BASE_LIFT := 150.0   # 估：冲击波基础浮空力
const HOP_MS := 460.0      # 第 1~2 帧总时长
const HOP_DX := 50.0       # 估：小跳前进距离 px

var _recover_ms := 0.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_recover_ms = -1.0
	play("earthbreak")


func on_frame(i: int, _f: Dictionary) -> void:
	if i == 1:
		var t := HOP_MS / 1000.0
		owner.vel = Vector3(HOP_DX / t * owner.facing, 0, DnfConst.GRAVITY * t * 0.5)
		owner.pos.z = maxf(owner.pos.z, 0.01)
	elif i == 3:
		owner.vel = Vector3.ZERO
		owner.pos.z = 0.0
		spawn("earthbreakin", Vector3(45, 0, 0), {"pct": prop(0, 198.0)})
		var out := spawn("earthbreakout", Vector3(45, 0, 0), {"pct": 0.0, "fixed": prop(1, 198.0)})
		if out.info != null:
			out.info.lift_up = BASE_LIFT * prop(3, 164.4) / 100.0


func on_landed() -> void:
	owner.vel = Vector3.ZERO


func on_ani_end() -> void:
	if _recover_ms < 0.0:
		_recover_ms = prop(4, 0.385) * 1000.0
		owner.ani.paused = true


func on_update(dt: float) -> void:
	if _recover_ms >= 0.0:
		_recover_ms -= dt
		if _recover_ms <= 0.0:
			finish()
