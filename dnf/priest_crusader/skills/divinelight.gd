extends "res://dnf/priest_crusader/crusader_skill.gd"
## 22 圣光守护  指令：→↑ + Space   决斗场 Lv13，CD 40s，MP 49，施放 0.7 秒
## 数值：prop(0)=lv(0)×0.001 持续 8 秒；prop(1)=lv(1) 忍受的伤害 5651。
## 原版说明：置身于神圣光环中，免疫一切物理伤害，效果持续一定时间。“忍受的伤害”= 光环能挡下的物理伤害总量，挡满后光环破碎。
## 实现：pre_hit_always 受击前钩子——光环存在时物理攻击的伤害从剩余量里扣：够扣就整下挡住（无伤害、无硬直），
##       不够扣则扣完剩余量、光环破碎，余下伤害照常结算。魔法攻击不受影响。
## 光效：character/priest/effect/animation/divinelight/appear、appear1/2（出现）→ stay、stay2、stay3（循环）；
##       挡下时 damage1~3；破碎 glass1~4；到时 disappear、disappear1/2。

var remain := 0.0


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]
	pre_hit_always = true


func on_start() -> void:
	begin_buff([])


func on_ani_end() -> void:
	var ms := prop(0, 8.0) * 1000.0
	remain = prop(1, 5651.0)
	var me = self
	owner.status.add_timer(ms, func(): me._off(false), "divinelight")
	owner.set_buff_fx("divinelight", {
		"start": [{"ani": fx_path("divinelight/appear")}, {"ani": fx_path("divinelight/appear1"), "back": true},
			{"ani": fx_path("divinelight/appear2")}],
		"loop": [{"ani": fx_path("divinelight/stay")}, {"ani": fx_path("divinelight/stay3"), "back": true},
			{"ani": fx_path("divinelight/stay2")}],
		"end": [{"ani": fx_path("divinelight/disappear")}, {"ani": fx_path("divinelight/disappear1"), "back": true},
			{"ani": fx_path("divinelight/disappear2")}]})
	finish()


func _off(broken: bool) -> void:
	if remain <= 0.0 and not broken:
		return
	remain = 0.0
	owner.clear_buff_fx("divinelight")
	if broken:
		for i in 4:
			owner.fx_once({"ani": fx_path("divinelight/glass%d" % (i + 1))})


func on_owner_pre_hit(hit: Dictionary) -> void:
	if remain <= 0.0 or hit["blocked"]:
		return
	var info: DnfAttackInfo = hit["info"]
	if info.attack_type != "physic" or hit["attacker"] == owner:
		return
	var dmg := float(hit["dmg"])
	owner.fx_once({"ani": fx_path("divinelight/damage1")})
	owner.fx_once({"ani": fx_path("divinelight/damage3"), "back": true})
	if dmg <= remain:
		remain -= dmg
		hit["blocked"] = true
		if remain <= 0.0:
			_off(true)
		return
	hit["dmg"] = int(dmg - remain)
	remain = 0.0
	_off(true)
