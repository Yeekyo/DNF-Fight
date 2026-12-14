extends "res://dnf/fighter_striker/fighter_striker.gd"
## 柔道家（女格斗家 growtype 4，觉醒：暴风眼 / 末日风暴）职业脚本。
## 继承散打脚本；格斗家通用技能（含背摔）复用散打脚本。专属技能脚本在 skills/：抛投、暴力抓取、螺旋彗星落、空绞锤、
## 霹雳肘击、野蛮冲撞、末日风暴（觉醒）；抓取放宽 / 暴力抓取加成在本文件下方统一处理。


# ================================================================== 抓取（柔道家）
## 暴力抓取（50）生效期间：mods.definite_grab_pct = 抓取攻击力增加率（%）。原版效果“抓取技能可以抓住浮空的敌人、
## 抓取攻击力增加”，这里：抓取判定放宽到浮空目标；所有抓取放手结算（info.is_grab）的伤害 ×(1 + pct%)。
## 背摔等复用散打的抓取技能通过 owner.find_grab_target / grab / release_target 自动生效。

func definite_grab_active() -> bool:
	return mods.has("definite_grab_pct")


## 能否抓住 t；allow_air = 技能本身能抓浮空（空绞锤），或暴力抓取期间。
func grabbable(t, allow_air := false) -> bool:
	if t == null or t.state in [State.DOWN, State.GETUP, State.GRABBED, State.DEAD] or t.is_invincible():
		return false
	if t.can_be_grabbed():
		return true
	return (allow_air or definite_grab_active()) and t.state in [State.AIR, State.HIT]


## 抓轰炮（被动 grabcannon）：背摔 / 抛投 / 螺旋彗星落找不到可抓目标、但攻击框碰到了无法抓取的敌人时推开并造成伤害
## （判定与结算在 skills/grabcannon.gd；背摔等复用散打的抓技也经由这里，无需改技能脚本）。
func find_grab_target():
	var t = find_grab_target_ex(false)
	if t == null and has_skill("grabcannon"):
		var gc = skill("grabcannon")
		gc.try_cannon()
	return t


func find_grab_target_ex(allow_air: bool):
	if world == null:
		return null
	for t in world.enemies_of(self):
		if grabbable(t, allow_air) and atk_touches(t):
			return t
	return null


func grab(target: DnfCharacter) -> bool:
	return grab_ex(target, false)


## 内核 grab 的放宽版：不经 target.can_be_grabbed()（浮空目标由 grabbable 决定）。
func grab_ex(target, allow_air: bool) -> bool:
	if not grabbable(target, allow_air):
		return false
	if target.cur_skill != null:
		target.end_skill(target.cur_skill, true)
	target.state = State.GRABBED
	target.state_ms = 0.0
	target.grabbed_by = self
	target.vel = Vector3.ZERO
	target.cur_atk = null
	target.play_motion("damage_1", 0, "none")
	grab_targets.append(target)
	return true


func release_target(target: DnfCharacter, info: DnfAttackInfo = null) -> void:
	if info != null and info.is_grab and definite_grab_active():
		var k := 1.0 + float(mods["definite_grab_pct"]) / 100.0
		info.power_pct *= k
		info.power_fixed *= k
	super.release_target(target, info)
