extends "res://dnf/priest_exorcist/exorcist_skill.gd"
## 49 狂乱锤击  指令：↓↓ + Z   决斗场 Lv15，CD 20s，MP 326
## 数值：prop(0)=lv(0) 锤击 102%；prop(1)~prop(2)=lv(2)~lv(3) 锤击次数 2~4（连按 Z 追加，估）；prop(3)=lv(1) 最后一击 153%；
##       prop(4)=lv(4) 冲击波范围 232px；prop(5)=lv(5) 冲击波固定 196；prop(6)=lv(6)×0.1 眩晕几率 22.2%；
##       prop(7)=lv(7) 眩晕 Lv64；prop(8)=lv(8)×0.001 眩晕 2.966 秒。
## ani：repeatedsmashstart（420ms，第 1~3 帧攻击）→ repeatedsmash（420ms，每遍一锤）×N → repeatedsmashfinal（840ms，
##      第 6 帧 [SET FLAG] 1 = 锤地，第 7~9 帧攻击，atk repeatedsmashfinal 击倒）。
## obj：po/repeatedsmashsub（锤地冲击波，固定伤害，按范围缩放，附带眩晕）。
## 估：冲击波基准宽度、追加锤击的输入窗口（任何时候按 Z 记一次）。

const BASE_RANGE := 200.0  # 估

var _hits := 0
var _extra := 0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	_hits = 0
	_extra = 0
	play("repeatedsmashstart")
	set_attack("repeatedsmash", prop(0, 102.0))


func on_update(_dt: float) -> void:
	if owner.inp.pressed(DnfInput.Key.SKILL):
		owner.inp.consume(DnfInput.Key.SKILL)
		_extra = mini(_extra + 1, int(prop(2, 4.0) - prop(1, 2.0)))


func on_ani_end() -> void:
	if phase == 0:
		_hits += 1
		if _hits < int(prop(1, 2.0)) + _extra:
			play("repeatedsmash")
			set_attack("repeatedsmash", prop(0, 102.0))
		else:
			phase = 1
			play("repeatedsmashfinal")
			set_attack("repeatedsmashfinal", prop(3, 153.0))
	else:
		finish()


func on_frame(_i: int, f: Dictionary) -> void:
	if phase == 1 and int(f.get("flag", -1)) == 1:
		var p := spawn("po/repeatedsmashsub", Vector3(60, 0, 0), {"pct": 0.0, "fixed": prop(5, 196.0), "max_hits": 1})
		p.scale_boxes(prop(4, 232.0) / BASE_RANGE, 1.0, 1.0, false)
		p.on_hit_cb = func(_o, target, _dmg):
			try_status(target, prop(6, 22.2), "stun", prop(8, 2.966) * 1000.0)
