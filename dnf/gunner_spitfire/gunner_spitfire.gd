extends "res://dnf/gunner_ranger/gunner_ranger.gd"
## 弹药专家（男神枪手 growtype 4，觉醒：大将军 / 黑玫瑰特种战队）职业脚本。
## 继承漫游枪手脚本：普攻仍是左轮射击（默认武器暂取左轮，估）。同基础职业的通用技能复用兄弟职业脚本。
##
## 特殊弹药（银弹 / 爆炎弹 / 冰冻弹）：装填后接下来 N 发普攻 / 跳射子弹带属性追加效果（漫游枪手的 _load_silver 钩子）。
##   同一时间只能装填一种：装填新弹药时旧弹药清空（估：原版弹药专家的常识规则，PVF 里没有明文）。
##   枪口火光按弹药换图（shooteffect/pistol%d%d：00 火 / 01 冰 / 03 银 / 04 普通，按图片颜色核对）。
##   爆炎弹：命中处生成 flamebulletfireexplosion.obj（火属性魔法 prop(1)% ），同一爆炸最多 sd(2)=2 段，第 2 段 ×sd(3)=50%（见 flamebullet.gd）。
##   冰冻弹：命中时追加冰属性魔法 prop(1)%，按 prop(2)% 几率冰冻 prop(3) 秒（见 freezebullet.gd）。
## 弹药装填写在 mods：ammo_kind（"silver"/"flame"/"freeze"）+ 各自的剩余发数（silver_bullets / flame_bullets / freeze_bullets）。

const AMMO_KEYS := {"silver": "silver_bullets", "flame": "flame_bullets", "freeze": "freeze_bullets"}
const MUZZLE_ARGS := {"silver": "03", "flame": "00", "freeze": "01"}
const FLAME_EXP := "po/flamebulletfireexplosion"


## 装填一种特殊弹药（清空其它弹药）。params：该弹药的命中参数（技能写入）。
func load_ammo(kind: String, count: int, params: Dictionary) -> void:
	for k in AMMO_KEYS:
		mods.erase(AMMO_KEYS[k])
	mods[AMMO_KEYS[kind]] = count
	mods["ammo_kind"] = kind
	mods["ammo_" + kind] = params
	if kind == "silver":
		mods["silver_pct"] = float(params.get("pct", 0.0))


func _ammo_kind() -> String:
	var k := String(mods.get("ammo_kind", ""))
	if k != "" and int(mods.get(AMMO_KEYS.get(k, ""), 0)) > 0:
		return k
	# 兼容漫游枪手的银弹脚本（只写 silver_bullets）
	return "silver" if int(mods.get("silver_bullets", 0)) > 0 else ""


func muzzle_args() -> String:
	return MUZZLE_ARGS.get(_ammo_kind(), "04")


func _load_silver(b: DnfPassiveObject) -> void:
	var kind := _ammo_kind()
	if kind == "silver" or kind == "":
		super._load_silver(b)
		return
	if b == null:
		return
	var key: String = AMMO_KEYS[kind]
	mods[key] = int(mods.get(key, 0)) - 1
	var p: Dictionary = mods.get("ammo_" + kind, {})
	var me = self
	b.on_hit_cb = func(o, target, _dmg):
		if kind == "flame":
			me._flame_explode(o.pos if o != null else target.pos, p)
		else:
			me._freeze_hit(target, p)


func _flame_explode(at: Vector3, p: Dictionary) -> void:
	var e := spawn_object(FLAME_EXP, Vector3.ZERO, {"pct": float(p.get("pct", 43.0)), "hit_interval_ms": 120.0,
		"max_hits": int(p.get("hits", 2))})
	e.pos = Vector3(at.x, at.y, maxf(0.0, at.z))
	if e.info != null:
		e.info.source = "flamebullet"
	var second := float(p.get("second", 50.0)) / 100.0
	var base := float(p.get("pct", 43.0))
	e.on_hit_cb = func(o, _t, _d):
		if o.info != null:
			o.info.power(base * second)   # 第 2 段起按比率


func _freeze_hit(target, p: Dictionary) -> void:
	if world == null or target == null:
		return
	var extra := DnfAttackInfo.from_dict({"attack_type": "magic", "element": "water", "reaction": "none"})
	extra.power(float(p.get("pct", 75.0)))
	extra.source = "freezebullet"
	extra.hitstop_ms = 0.0
	world.apply_hit(self, target, extra)
	if world.roll(float(p.get("chance", 11.3))):
		target.apply_status("freeze", float(p.get("ms", 2263.0)), {}, self)
