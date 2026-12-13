extends DnfSkill
## 变身贝亚娜期间的两招（不在 skills.json 里，由 bellatrix.gd 创建；数值读变身贝亚娜的等级数值）：
##   苍天击（bellatrixupper，Z）：animation/bellatrix/uppernone + bellatrixupper.atk，固定 lv12=120，浮空力 ×lv13×0.2=100%，冷却 2 秒。
##   天地碎霸（bellatrixswing，←→ + Z）：animation/bellatrix/swingnone + bellatrixswing.atk 斩击固定 lv14=60；
##       第 5 帧（斩击结束）在前方生成 bellatrixswingexplosion.obj 爆炸，魔法固定 lv15=240，冷却 7 秒。
##   两招都可在普通攻击中强制使用（usable_states 含 ATTACK / DASH_ATTACK）。
## 估：爆炸生成位置（前方 EXPLODE_X）。

const EXPLODE_X := 120.0

var bell = null   # bellatrix.gd


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH,
		DnfCharacter.State.ATTACK, DnfCharacter.State.DASH_ATTACK]


func extra_condition() -> bool:
	return owner.bellatrix_on


func on_start() -> void:
	owner.vel = Vector3.ZERO
	if key == "bellatrixupper":
		play("animation/bellatrix/uppernone")
		var a := set_attack("attackinfo/bellatrixupper", 0.0, bell.lv(12, 120.0))
		a.lift_up *= bell.lv(13, 500.0) * 0.2 / 100.0
	else:
		play("animation/bellatrix/swingnone")
		set_attack("attackinfo/bellatrixswing", 0.0, bell.lv(14, 60.0))


func on_frame(i: int, _f: Dictionary) -> void:
	if key == "bellatrixswing" and i == 4 and not vars.get("exp", false):
		vars["exp"] = true
		var p := spawn("po/bellatrixswingexplosion", Vector3(EXPLODE_X, 0, 0), {"pct": 0.0, "fixed": bell.lv(15, 240.0)})
		if p.info != null:
			p.info.power(0.0, bell.lv(15, 240.0))


func on_ani_end() -> void:
	finish()
