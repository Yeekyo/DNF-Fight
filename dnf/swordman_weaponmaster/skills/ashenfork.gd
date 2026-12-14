extends DnfSkill
## 16 银光落刃  指令：(跳跃状态下) Z    决斗场 Lv30  CD 5s
## 数值：prop(0) = lv(0) 下刺物理攻击力 198%   prop(1) = lv(1) 冲击波固定伤害 198   prop(2) = lv(2) 冲击波大小比率 128%
## [static data] pvp：[50, 10, 50, 75]（含义未确认，未用）
## ani：无专用动作 —— 用 jumpattack 第 2 帧（剑尖向下、攻击框最大）作为下刺保持姿势（估）
## atk：attackinfo/ashenfork（击倒，推 270 浮空 180）
## obj：po/ashenforksub（落地冲击波，决斗场用 .[pvp] 动画；攻击框按 prop(2) 横向/纵深放大）
## 行为：空中按 Z → 斜向下急降刺击，落地产生冲击波后收招。
## 武器：钝器精通 prop(6) 冲击波范围 +100%；巨剑精通 prop(7) 多段物理攻击力 16%（追加一次冲击波判定，估）。
## 估：DIVE_VX / DIVE_VZ、落地硬直 LAND_MS。

const DIVE_VX := 260.0     # 估：下刺横向速度
const DIVE_VZ := -950.0    # 估：下刺竖直速度
const LAND_MS := 250.0     # 估：落地收招时间


func setup() -> void:
	usable_states = [DnfCharacter.State.JUMP, DnfCharacter.State.JUMP_ATTACK]


func trigger_priority() -> int:
	return 110


func want_trigger(inp: DnfInput) -> bool:
	if owner.pos.z < 20.0:  # 估：离地太近不能用
		return false
	if inp.pressed(DnfInput.Key.SKILL):
		inp.consume(DnfInput.Key.SKILL)
		return true
	return false


func smoke_prepare(_target) -> void:
	owner.start_jump(false)
	owner.pos.z = 110.0
	owner.vel = Vector3(0, 0, 0)


func on_start() -> void:
	phase = 0
	owner.play_hold_frame("animation/jumpattack", 2)
	set_attack("ashenfork", prop(0, 198.0))
	owner.vel = Vector3(DIVE_VX * owner.facing, 0.0, DIVE_VZ)
	owner.gravity_scale = 0.0
	if owner.pos.z <= 0.5:  # 地面强制释放：直接落地
		on_landed()


func on_update(_dt: float) -> void:
	if phase == 1 and t_ms - float(vars.get("land_t", 0.0)) >= LAND_MS:
		finish()


func on_landed() -> void:
	if phase == 1:
		return
	phase = 1
	vars["land_t"] = t_ms
	owner.gravity_scale = 1.0
	owner.vel = Vector3.ZERO
	owner.cur_atk = null
	owner.play_hold_frame("animation/jumpattack", 5)
	var s := prop(2, 128.0) / 100.0
	var bm: DnfSkill = owner.mastery("bluntmastery")
	if bm != null:   # 钝器精通：冲击波范围 +prop(6)%
		s *= 1.0 + bm.prop(6, 100.0) / 100.0
	# life_ms 540：叠加层 ashenforksubdust（9×43+150ms）比主动画（6×55ms，后两帧无攻击框）长，延长存活让扬尘播完（估）
	var p := spawn("po/ashenforksub", Vector3(20, 0, 0), {"pct": 0.0, "fixed": prop(1, 198.0), "life_ms": 540.0})
	owner.scale_object_boxes(p, s, s, 1.0)
	var hm: DnfSkill = owner.mastery("heavyswordmastery")
	if hm != null:   # 巨剑精通：多段物理攻击力 prop(7) = 16%（估：同一冲击波追加一次判定）
		var p2 := spawn("po/ashenforksub", Vector3(20, 0, 0), {"pct": hm.prop(7, 16.0)})
		owner.scale_object_boxes(p2, s, s, 1.0)


func on_ani_end() -> void:
	pass


func on_end(_interrupted: bool) -> void:
	owner.gravity_scale = 1.0
