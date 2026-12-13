extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 93 觉醒：苍龙击  指令：↑↑↓↓ + Z   决斗场 Lv1，CD 140s，MP 900（觉醒）
## 数值：prop(0)=lv(0) 盘旋时物理、魔法攻击力 41% ×2；prop(1)=lv(1) 苍龙巨兵爆炸物理、魔法攻击力 91%；
##       sd = [200, 259, 179, 339, 50, 60]（含义未确认，未用）。
## ani：bluedragon1（24 帧 4100ms：第 3~6、8~11 帧两段盘旋攻击，后段收势）→ bluedragon2（820ms 召唤）→ bluedragon3（420ms 收招）。
## atk：attackinfo/bluedragon（横推 200 浮空 50）。
## obj：po/bluedragontotem（苍龙巨兵：totem1 出现 1720ms → exphit 爆炸 2000ms 带攻击框，atk bluedragontotem 击倒、上挑 400），
##      po/pentagonbluedragon（五芒星结界，原版 .act 驱动，未还原）。
## 原文“物理、魔法攻击力”：每段同时结算一次物理（atk 文件）和一次等量魔法伤害（程序结算）。“×2” 理解为两段盘旋各一次（估）。
## 光效：character/priest/effect/animation/bluedragon/*（龙头 / 龙身 / 龙门等，未逐一挂上，见汇报）。
## 估：巨兵生成距离 TOTEM_DX、两段的切分帧、魔法部分的受击反应（无）。数值按原版决斗场数据，觉醒偏弱属原数据。

const TOTEM_DX := 160.0   # 估
const GROUP_FRAMES := [3, 8]
const MAGIC := {"attack_type": "magic", "element": "none", "reaction": "none"}


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.super_armor_ms = maxf(owner.super_armor_ms, 4100.0)   # 估：觉醒施放期间霸体
	play("bluedragon1")


func on_frame(i: int, _f: Dictionary) -> void:
	if phase == 0 and i in GROUP_FRAMES:
		set_attack("bluedragon", prop(0, 41.0))


func on_hit(target, info: DnfAttackInfo, _dmg: int) -> void:
	if info != null and info.source == key and owner.world != null:
		owner.world.apply_hit(owner, target, info_from(MAGIC, prop(0, 41.0)))


func on_ani_end() -> void:
	match phase:
		0:
			phase = 1
			play("bluedragon2")
			_totem()
		1:
			phase = 2
			play("bluedragon3")
		_:
			finish()


func _totem() -> void:
	var p := spawn("po/bluedragontotem", Vector3(TOTEM_DX, 0, 0), {"motion": "po/animation/bluedragontotem/totem1",
		"pct": prop(1, 91.0), "life_ms": 1720.0 + 2000.0, "max_hits": 1})
	var me = self
	p.on_update_cb = func(o, _dt):
		if not o.vars.get("exp", false) and o.t_ms >= 1720.0:
			o.vars["exp"] = true
			o.set_motion("po/animation/bluedragontotem/exphit")
			o.world.play_fx("passiveobject/character/priest/animation/bluedragontotem/expnova1.ani", o.pos, o.facing)
	p.on_hit_cb = func(_o, target, _dmg):
		if me.owner.world != null:
			me.owner.world.apply_hit(me.owner, target, me.info_from(MAGIC, me.prop(1, 91.0)))
