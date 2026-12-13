extends DnfSkill
## 125 双重锤击  指令：↓↓ + Z  决斗场 Lv20，CD 10s，MP 193.83
## skl：“利用武器锤击敌人，然后在空中用力旋转身体并再次向敌人发出强威力的锤击。”
## 数值：prop(0)=lv0 第一击 84%；prop(1)=lv1 最后一击 196%；prop(2)=lv2 冲击波独立物理攻击力 176（固定，fixed_part 通道）；
##       prop(3)=lv3 冲击波范围 119%。
## 动作：doubleswing1.ani（6 帧，第 2~5 帧攻击框）+ doubleswing1.atk → doubleswing2.ani（8 帧，第 4~5 帧攻击框，
##       第 5 帧 [SET FLAG] 1 = 锤地）+ doubleswing2.atk；锤地时在身前生成 doubleswing.obj 冲击波（basic up / etc down 两层），按范围比率放大。
## 估：冲击波生成位置（身前 WAVE_X）。

const WAVE_X := 70.0


func on_start() -> void:
	owner.vel = Vector3.ZERO
	play("animation/doubleswing1")
	set_attack("attackinfo/doubleswing1", prop(0, 84.0))


func on_frame(_i: int, f: Dictionary) -> void:
	if phase == 1 and int(f.get("flag", -1)) == 1 and not vars.get("wave", false):
		vars["wave"] = true
		var p := spawn("po/doubleswing", Vector3(WAVE_X, 0, 0), {"pct": 0.0, "fixed": prop(2, 176.0)})
		if p.info != null:
			p.info.power(0.0, prop(2, 176.0))
		var s := prop(3, 119.0) / 100.0
		p.scale_boxes(s, s, 1.0)


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		owner.skill_goto("animation/doubleswing2", "attackinfo/doubleswing2")
		owner.cur_atk.power(prop(1, 196.0))
		owner.cur_atk.source = key
		return
	finish()
