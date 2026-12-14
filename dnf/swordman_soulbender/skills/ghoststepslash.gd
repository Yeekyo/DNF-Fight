extends DnfSkill
## 60 鬼影闪  指令：←→→ + Z    决斗场 Lv13  CD 20s  MP 347
## 数值：prop(0) = lv(0) 魔法攻击力 460%   prop(1) = sd(0) 移动距离 300px
## 原版说明：以极快的速度向前移动一段距离并斩击敌人，只能在[凭依]（鬼影步）的前冲并进入无敌状态时使用；
##           被斩击的敌人在一定时间内进入禁锢状态，状态结束时附加暗属性伤害。凯贾在场时追加 [鬼影闪]附加伤害（keiga prop(5)）。
## ani：ghoststepslashready（240ms 起手）→ ghoststepslashmove（400ms，前冲）
## obj：po/ghoststepslash（ghoststepslash1：第 0 帧 [-153..352] 的斩痕判定框；add object effect ghoststepslash2）
## atk：attackinfo/ghoststepslash（暗属性魔法，reaction none）—— 禁锢结束时的伤害
## 实现：前冲期间无敌、移动 prop(1)；结束时在起点放斩痕物件（仅画面），对斩痕框内的敌人施加禁锢 HOLD_MS，
##       禁锢结束时结算 prop(0) + 凯贾加成 的伤害。
## 估：HOLD_MS、只要求“凭依中 + 前冲”而不要求正处于无敌时间段。

const HOLD_MS := 1000.0     # 估：禁锢时间
const FX := "character/swordman/effect/animation/ghoststepslash/"
const GS_FX := "character/swordman/effect/animation/ghoststep/"

var _start := Vector3.ZERO


func setup() -> void:
	usable_states = [DnfCharacter.State.DASH]


func extra_condition() -> bool:
	var gs = owner.skill("ghoststep")
	return gs != null and gs.possessed()


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("ghoststepslashready")
	_hide_stay()


## 起手动作 ghoststepslashready 叠加的 ghoststep/slashready1/2（skill_fx）是同一个鬼影的出招姿势，
## 凭依常驻鬼影 stay1/2 同时显示会出现两个鬼影：鬼影闪期间暂时撤掉凭依特效，结束后恢复（估）。
## 撤销 buff_fx 会播它的 end（disappear 消失动画），这里先就地去掉 end 再撤销，避免鬼影闪起手时播“消失”。
func _hide_stay() -> void:
	var spec = owner.buff_fx.get("ghoststep", null)
	if spec is Dictionary:
		vars["stay_hidden"] = true
		spec.erase("end")
		owner.clear_buff_fx("ghoststep")


func _restore_stay() -> void:
	if not vars.get("stay_hidden", false):
		return
	vars["stay_hidden"] = false
	var gs = owner.skill("ghoststep")
	if gs != null and gs.possessed():   # 凭依期间才恢复（不重播 appear 出现动画）
		owner.set_buff_fx("ghoststep", {
			"loop": [{"ani": GS_FX + "stay1.ani"}, {"ani": GS_FX + "stay2.ani"}],
			"end": [{"ani": GS_FX + "disappear1.ani"}, {"ani": GS_FX + "disappear2.ani"}]})


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		_start = owner.pos
		var a := play("ghoststepslashmove")
		owner.invincible_ms = maxf(owner.invincible_ms, a.total_ms() + 100.0)
		move_forward(prop(1, 300.0) / maxf(0.1, a.total_ms() / 1000.0))
		owner.fx_once({"ani": FX + "move.ani"})
		return
	owner.vel.x = 0.0
	_slash()
	finish()


func on_end(_interrupted: bool) -> void:
	_restore_stay()


func _slash() -> void:
	var p := spawn("po/ghoststepslash", Vector3((_start.x - owner.pos.x) * owner.facing, _start.y - owner.pos.y, 0))
	p.info = null   # 斩痕只是画面，伤害在禁锢结束时结算
	var box := [-153, -50, 15, 505, 100, 95]   # po/ghoststepslash1 第 0 帧攻击框
	var wb := DnfBox.list_to_world([box], _start, owner.facing)
	var bonus := 0.0
	var kg = owner.skill("keiga")
	if kg != null:
		bonus = kg.bonus_pct()
	for t in owner.world.enemies_of(owner) if owner.world else []:
		if t.is_invincible() or t.state == DnfCharacter.State.DEAD:
			continue
		if not DnfBox.any_overlap(wb, t.world_dmg_boxes()):
			continue
		t.apply_status("hold", HOLD_MS, {}, owner)
		owner.world.play_fx(FX + "skull.ani", t.pos, owner.facing, {})
		var me = self
		var info := DnfAttackInfo.from_file(owner.cid, "attackinfo/ghoststepslash")
		info.power(prop(0, 460.0) + bonus)
		info.source = key
		t.status.add_timer(HOLD_MS, func(): me._finish_hit(t, info), "ghoststepslash")


func _finish_hit(t, info: DnfAttackInfo) -> void:
	if is_instance_valid(t) and owner.world != null and t.state != DnfCharacter.State.DEAD:
		owner.world.apply_hit(owner, t, info)
