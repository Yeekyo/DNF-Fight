extends DnfSkill
## 24 怒气爆发  指令：↓↑ + Z    决斗场 Lv17  CD 16s  MP 299
## 数值：prop(0) = lv(0) 物理攻击力 60（固定）   prop(1) = lv(2) 冲击波物理攻击力 85（固定）
## [static data] sd(0)=4 / sd(1)=450 / sd(2)=450 / sd(3)=700 / sd(4)=1：估为 爆发半径（横 / 纵深）与浮空力；sd(0)、sd(4) 用途不明
## 原版说明：向自身周围的敌人爆发怒气，使周围的敌人受到物理伤害并浮空。
## 原版没有专用身体动作 / 攻击信息（技能行为在程序里）：施放动作用 chr [buff motion]（summon2，第 9 帧爆发），
## 爆发特效 bloodboom 的图在本客户端缺失，改用血之狂暴的 frenzy/blast（同一套血光图，估）。
## 实现：爆发时对横向 sd(1)、纵深 sd(2)/2 椭圆内的敌人结算：近身（CLOSE 内）吃本体 prop(0) + 冲击波 prop(1)，其余只吃冲击波；
##       全部浮空 LIFT。血之狂暴中攻击力 +10%、冷却 −1.5 秒（职业脚本）。
## 估：CLOSE、LIFT（sd(3)=700 原值过高，按 0.4 倍）。

## 伤害单位：原版标为固定伤害（类型 -2），走内核固定伤害通道（固定值 × 攻击力 / FIXED_ATK_DIV，见 dnf_const.gd）。
const CLOSE := 120.0
const LIFT := 280.0
const FX := "character/swordman/effect/animation/frenzy/"


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		_blast()


func _blast() -> void:
	owner.fx_once({"ani": FX + "blast.ani"})
	owner.fx_once({"ani": FX + "cast.ani"})
	if owner.world == null:
		return
	var rx := sd(1, 450.0)
	var ry := sd(2, 450.0) * 0.5
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD or t.is_invincible():
			continue
		var dx: float = (t.pos.x - owner.pos.x) / rx
		var dy: float = (t.pos.y - owner.pos.y) / ry
		if dx * dx + dy * dy > 1.0:
			continue
		var info := DnfAttackInfo.new()
		info.attack_type = "physic"
		info.reaction = "damage"
		info.lift_up = LIFT
		info.push_aside = 100.0
		info.hit_wav = "FLAMES_HIT"
		var fixed := prop(1, 85.0)
		if absf(t.pos.x - owner.pos.x) <= CLOSE:
			fixed += prop(0, 60.0)
		info.power(0.0, fixed)
		info.source = key
		owner.world.apply_hit(owner, t, info)


func on_ani_end() -> void:
	finish()
