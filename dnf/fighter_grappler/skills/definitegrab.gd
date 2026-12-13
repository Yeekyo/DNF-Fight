extends DnfSkill
## 50 暴力抓取  指令：↑↑ + Space  决斗场 Lv10，CD 36s，MP 115.26，施放 500ms
## 数值：prop(0)=lv0×0.001 持续 12.15 秒  prop(1)=lv1 抓取攻击力增加率 20%；[static data] -120（含义不明）。
## 原版：一段时间内抓取技能可以抓住浮空的敌人，抓取攻击力增加。
##   equipment/character/fighter/custom/skill_definitegrab 是后期时装特效，60 版没有专属光效。
## 实现：buff motion 施放；mods.definite_grab_pct = prop(1)，持续 prop(0) 秒（同 key 计时器，重复施放刷新）。
##   效果在柔道家职业脚本里统一结算（fighter_grappler.gd：grabbable / grab / release_target）。

const KEY := "definite_grab"


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")
	var o = owner
	o.add_timer(prop(0, 12.15) * 1000.0, func(): o.mods.erase("definite_grab_pct"), KEY)
	o.mods["definite_grab_pct"] = prop(1, 20.0)


func on_ani_end() -> void:
	finish()
