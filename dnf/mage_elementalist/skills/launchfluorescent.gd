extends "res://dnf/mage_elementalist/mage_skill.gd"
## 17 光电鳗  指令：↓↑ + Z   决斗场 Lv10，CD 5s，读条 500ms（蓄气型，光属性）
## 数值（a~b = 未蓄气~满蓄气）：prop(0)~prop(1) 持续时间 2.621~3.931s；prop(2)/prop(3) 魔法攻击力 20% + 3；
##       prop(4)/prop(5) 满蓄气 52% + 7；prop(6)~prop(7) 大小 115.5~138.6%；蓄气时间上限 = sd(2)×0.001 = 0.6s；
##       电鳗数量 = sd(1) = 3。
## obj：po/launchfluorescent（LaunchFluorescent1.ani 带攻击框，第 1~3 帧 loop_start/loop_end 循环；
##      [etc motion] 2 电球发光层 / 3 鳗鱼身体（normal 混合）/ 4 鳗鱼发光层，均为循环 ani）；atk launchfluorescent（光属性）。
## 画面：主动画 loop=0 但原版第 1~3 帧循环（loop_end 999），脚本让主动画在 1~3 帧循环；2~4 层用 buff_fx loop 常驻
##       （不走 obj_overlays：叠加表按生成时的 ani.loop 决定只播一遍）。
## 原版：向自身发射 3 条电鳗，环绕施放者旋转并逐渐扩散，持续多段伤害。
## 实现：3 个对象均分角度，绕施放者（跟随移动）旋转，半径随时间线性增大；同一目标多段命中间隔 HIT_MS。
## 估：OMEGA（角速度）、R0/R_SPEED（初始半径/扩散速度）、HIT_MS、环绕高度、纵深压扁系数 0.5。

const OMEGA := TAU / 1.0   # 估：1 秒一圈
const R0 := 30.0           # 估
const R_SPEED := 90.0      # 估：px/s
const HIT_MS := 300.0      # 估
const H := 40.0            # 估
const LOOP_START := 1      # LaunchFluorescent1.ani 的 loop_start / loop_end 帧
const LOOP_END := 3
const PO_ANI := "passiveobject/character/mage/animation/"


func setup() -> void:
	cast_motion = "throw_2"
	release_frame = 1
	charge_max_ms = sd(2, 600.0)
	element = "light"


func on_start() -> void:
	begin_cast()


func on_release() -> void:
	var me = self
	var n := int(sd(1, 3.0))
	var life := by_charge(prop(0, 2.6), prop(1, 3.9)) * 1000.0
	var face: int = owner.facing
	for k in n:
		var a0 := TAU * k / n
		var p := spawn("po/launchfluorescent", Vector3(R0, 0, H), {
			"life_ms": life, "hit_interval_ms": HIT_MS,
			"pct": by_charge(prop(2), prop(4)), "fixed": by_charge(prop(3), prop(5)),
			"on_update": func(o, _dt):
				var t: float = o.t_ms / 1000.0
				var r := R0 + R_SPEED * t
				var a := a0 + OMEGA * t
				o.pos = me.owner.pos + Vector3(cos(a) * r * face, sin(a) * r * 0.5, H)
				if o.ani.index >= LOOP_END + 1:
					o.ani.set_frame(LOOP_START),
		})
		p.ani.loop = true
		p.set_buff_fx("layers", {"loop": [{"ani": PO_ANI + "launchfluorescent2.ani"},
			{"ani": PO_ANI + "launchfluorescent3.ani"}, {"ani": PO_ANI + "launchfluorescent4.ani"}]})
		scale_obj_boxes(p, by_charge(prop(6, 115.0), prop(7, 138.0)) / 100.0)
