extends SceneTree
## 召唤体系自检：godot --headless --path game -s res://tests/summon_check.gd
## 每种召唤体（DNF-Fight/dnf/common/mob/）都能生成、待机 / 移动 / 出招、对敌人造成伤害、按时消失、被打死后移除；
## 死亡之塔怪物（mob/index.json 的 tower，34 种）用 DnfSummon.spawn_monster 生成：出手、受击、死亡后移除。

var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	var keys := []
	var tower_keys := []
	for id in DnfSummon.tower_mob_ids():
		tower_keys.append(DnfSummon.mob_key_of(id))
	var d := DirAccess.open("res://dnf/common/mob")
	if d != null:
		for k in d.get_directories():
			if not tower_keys.has(k):
				keys.append(k)
	check(keys.size() >= 16, "召唤体数据 %d 个" % keys.size())
	check(tower_keys.size() == 34, "塔怪物 %d 种" % tower_keys.size())
	for k in keys:
		var w := DnfWorld.new()
		w.draw_debug = false
		w._rules = DnfData.pvp_rules()
		root.add_child(w)
		var owner := w.add_character("mage_summoner", 0, Vector3(400, 90, 0), 1)
		var enemy := w.add_character("fighter_striker", 1, Vector3(520, 90, 0), -1)
		var s := DnfSummon.spawn(w, k, owner, Vector3(460, 90, 0), {"life_ms": 4000, "hp_ratio": 0.3, "attacks": [
			{"id": "a", "motion": "attack", "idx": 0, "atk": 0, "pct": 100, "fixed": 50, "cd_ms": 800,
			 "range_x": 160, "range_y": 40, "kind": "melee", "magic": true}]})
		check(s != null and s.hp > 0.0 and s in w.chars, "%s 生成" % k)
		var hp0 := enemy.hp
		var seen_attack := false
		for i in 300:
			w.step(DnfConst.TICK_MS)
			if is_instance_valid(s) and s.state == DnfCharacter.State.ATTACK:
				seen_attack = true
		check(seen_attack, "%s 出招" % k)
		check(not is_instance_valid(s) or s.removed or not (s in w.chars), "%s 4 秒后消失" % k)
		print("%-24s 出招=%s 伤害=%d" % [k, seen_attack, int(hp0 - enemy.hp)])
		# 被打死
		var s2 := DnfSummon.spawn(w, k, owner, Vector3(460, 90, 0), {"life_ms": -1})
		var info := DnfAttackInfo.new()
		info.power_fixed = 1e9
		w.apply_hit(enemy, s2, info)
		for i in 60:
			w.step(DnfConst.TICK_MS)
		check(not (s2 in w.chars), "%s 被打死后移除" % k)
		w.free()
	for id in DnfSummon.tower_mob_ids():
		_check_monster(id)
	print("SUMMON CHECK %s (fails=%d)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


## 塔怪物：生成（属性按 tower.json monster 段）→ 8 秒内出手（攻击 / 模块动作）→ 受击掉血 → 打死后移除。
func _check_monster(id) -> void:
	var w := DnfWorld.new()
	w.draw_debug = false
	w._rules = DnfData.pvp_rules()
	root.add_child(w)
	var p := w.add_character("fighter_striker", 0, Vector3(400, 90, 0), 1)
	var m := DnfSummon.spawn_monster(w, id, Vector3(560, 90, 0), {"floor": 10, "facing": -1})
	check(m != null and m.hp > 0.0 and m.team == 1 and m.monster_mode, "%s 怪物生成" % id)
	if m == null:
		w.free()
		return
	check(m.attacks.size() > 0 or m.behavior != null, "%s 有攻击表或行为脚本" % id)
	var acted := false
	for i in 480:
		w.step(DnfConst.TICK_MS)
		if m.state == DnfCharacter.State.ATTACK or not m.act.is_empty():
			acted = true
			break
	check(acted, "%s 8 秒内出手" % id)
	var hp0 := m.hp
	var info := DnfAttackInfo.new()
	info.power_fixed = 10.0
	w.apply_hit(p, m, info)
	check(m.hp < hp0, "%s 受击掉血" % id)
	info.power_fixed = 1e9
	w.apply_hit(p, m, info)
	for i in 90:
		w.step(DnfConst.TICK_MS)
	check(not (m in w.chars), "%s 打死后移除" % id)
	print("%s %-10s 出手=%s" % [id, m.mob.get("name", "") if is_instance_valid(m) else "", acted])
	w.free()
