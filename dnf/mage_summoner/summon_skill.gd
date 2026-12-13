extends DnfSkill
## 召唤师召唤技能公共流程（不设 class_name；技能脚本 extends 本文件）。召唤体实体见 DNF-Fight/dnf/common/dnf_summon.gd。
## 原版：skl [static data] = [类型(0 精灵 / 2 契约), 属性, monster.lst 编号, …]；召唤物是 monster/*.mob，行为在 exe 里。
## 施放：cast1（起手）→ 召唤 → cast2（收招），召唤体在身前出现；同一张地图超过上限时最早召唤的消失。
## 数值：level_property 逐项读 prop(i)（存在时间、数量上限、各招冷却 / 攻击力），伤害以召唤者面板结算（DnfSummon._init_stats）。

const SPAWN_DX := 70.0           # 估：召唤体出现在身前多远
const HP_RATIO := 0.35           # 估：召唤体 HP = 召唤者 HP 上限 × 本值 × .mob [ability category] HP MAX%

var mob_key := ""                # DNF-Fight/dnf/common/mob/<名>
var per_cast := 1                # 一次召唤几个
var map_cap := 1                 # 同一张地图上限
var cast_motions := ["throw_3-1", "throw_3-2"]
var _phase := 0


func on_start() -> void:
	_phase = 0
	owner.vel = Vector3.ZERO
	owner.play_motion(cast_motions[0], 0, "cast")


func on_ani_end() -> void:
	if _phase == 0:
		_phase = 1
		do_summon()
		owner.play_motion(cast_motions[1], 0, "cast")
	else:
		finish()


## 召唤：生成 per_cast 个，超过 map_cap 时让最早的消失。
func do_summon() -> Array:
	var out: Array = []
	var opts := spawn_opts()   # 先取参数（精灵在这里设置 per_cast / map_cap）
	for i in per_cast:
		var at: Vector3 = owner.pos + Vector3(owner.facing * (SPAWN_DX + 25.0 * i), (i % 3 - 1) * 18.0, 0.0)
		at.z = 0.0
		var s := DnfSummon.spawn(owner.world, mob_key, owner, at, opts.duplicate(true))
		s.tags["skill"] = key
		on_spawned(s)
		out.append(s)
	var mine: Array = owner.world.summons_of(owner, mob_key)
	while mine.size() > map_cap:
		mine.pop_front().expire(false)
	return out


## 子类覆写：召唤参数（attacks、brain 等）。
func spawn_opts() -> Dictionary:
	return {"life_ms": prop(1, 20.0) * 1000.0, "hp_ratio": HP_RATIO, "level": int(prop(0, owner.level)), "attacks": attacks()}


func attacks() -> Array:
	return []


func on_spawned(_s: DnfSummon) -> void:
	pass


## .mob [attack kind] 第 i 种攻击的横向 / 纵深射程（每 12 个数一组，第 5 / 9 个，推测）。
func mob_range(i: int, default_x := 100.0) -> Vector2:
	var c := DnfData.character("common/mob/" + mob_key)
	var ak: Array = c.get("mob", {}).get("attack_kind", [])
	if i < ak.size() and ak[i] is Array and ak[i].size() > 8 and float(ak[i][4]) > 0.0:
		return Vector2(float(ak[i][4]), maxf(20.0, float(ak[i][8])))
	return Vector2(default_x, 30.0)


## 一条攻击配置（DnfSummon.attacks 条目）。
func atk_entry(id: String, motion: String, idx: int, atk, pct: float, fixed: float, cd_s: float, rng: Vector2, extra := {}) -> Dictionary:
	var e := {"id": id, "motion": motion, "idx": idx, "atk": atk, "pct": pct, "fixed": fixed, "cd_ms": cd_s * 1000.0,
		"range_x": rng.x, "range_y": rng.y, "kind": "melee"}
	e.merge(extra, true)
	return e
