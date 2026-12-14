extends "res://dnf/mage_elementalist/mage_skill.gd"
## 26 虚无之球  指令：→↓→ + Z   决斗场 Lv21，CD 8s，读条 800ms（蓄气型，暗属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 射程 806.9~968.3px；prop(2)~prop(3) 魔法攻击力 57~137%（每段）；
##       prop(4)~prop(5) 球体大小 134.5~161.4%；蓄气时间上限 = sd(2)×0.001 = 1s。
## obj：po/void（Void1.ani：0~6 帧出现，第 7 帧 delay=10000 保持帧（飞行中），8~11 帧消散；每帧都有攻击框；
##      atk po/attackinfo/void 暗属性）。voiditemhit 只打物件（damage_except_human），不用。
## 原版：缓慢向前飞行的黑色球体，对接触的敌人每 0.5 秒造成一次暗属性伤害（说明：“攻击间隔为0.5秒”）。
## 实现：飞行期间停在保持帧，飞完射程后播放消散帧；同一目标命中间隔 500ms。
## 估：SPEED、发射位置/高度；读条/释放用 throw motion 3（cast1/cast2）。
## 画面：蓝电环 void2 由 obj_overlays 叠加（与 void1 帧数 / delay 一致，含 10000ms 保持帧；脚本 hold 主动画时叠加层不同步，
##       需要内核支持叠加层跟随主动画帧号，见提案 engine_needs）。

const SPEED := 200.0   # 估：px/s
const HIT_MS := 500.0  # 来自说明文字
const HOLD := 7


func setup() -> void:
	cast_motion = "throw_3"
	release_frame = 1
	charge_max_ms = sd(2, 1000.0)
	element = "dark"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var rng := by_charge(prop(0, 800.0), prop(1, 960.0))
	var fly_ms := rng / SPEED * 1000.0
	var p := spawn("po/void", Vector3(60, 0, 45), {
		"vel": Vector3(SPEED, 0, 0), "life_ms": fly_ms + 1100.0, "hit_interval_ms": HIT_MS,
		"pct": by_charge(prop(2), prop(3)),
		"on_update": func(o, _dt):
			if o.ani.index == HOLD:
				if o.t_ms < fly_ms:
					o.ani.hold()
				else:
					o.ani.set_frame(HOLD + 1)
			if o.t_ms >= fly_ms:
				o.vel = Vector3.ZERO
			# 消散帧播完即移除（不留到 life_ms）：蓝电环叠加层 void2（obj_overlays）随物件一起撤掉，不在原地多停
			if o.ani.finished:
				o.kill(),
	})
	scale_obj_boxes(p, by_charge(prop(4, 134.0), prop(5, 161.0)) / 100.0)
