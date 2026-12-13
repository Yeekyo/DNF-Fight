extends "res://dnf/mage_summoner/summon_skill.gd"
## 82 契约召唤：征服者凯西利亚斯（觉醒）  ↑↑↓↓ + Z
## 原版：monster 60024 casillas.mob（本客户端只有 stay / move 两个动作，剑技由程序控制；本体图在已裁剪的包
## sprite_monster_casillas_body.NPK 里，缺图时只显示影子与伤害）。上限 prop(1)=1，存在 prop(2) 秒，召唤时扣召唤者 HP 上限 prop(3)%。
## 夜冥流·不动剑 / 疾风剑 / 残心剑：冷却 prop(4..6) 秒，物理 prop(7..9)%，射程取 .mob [attack kind]（260 / 300 / 350）。
## 必杀剑·千鬼杀：出场时对前方 400（估）内敌人 prop(10)% × 5 段；必杀剑·狱冥天地：消失时周围 300 × 80（估）prop(11)%。


func setup() -> void:
	mob_key = "casillas"


func spawn_opts() -> Dictionary:
	map_cap = int(prop(1, 1))
	var o := super.spawn_opts()
	o["life_ms"] = prop(2, 20.0) * 1000.0
	return o


func attacks() -> Array:
	return [
		atk_entry("fudo", "waiting", 0, "", prop(7, 285), 0.0, prop(4, 1.77), mob_range(0, 260), {"kind": "ranged", "hit_ms": 150}),
		atk_entry("shippu", "waiting", 0, "", prop(8, 343), 0.0, prop(5, 3.54), mob_range(1, 300), {"kind": "ranged", "hit_ms": 150, "hits": 2, "hit_gap_ms": 150}),
		atk_entry("zanshin", "waiting", 0, "", prop(9, 457), 0.0, prop(6, 7.07), mob_range(2, 350), {"kind": "ranged", "hit_ms": 200, "reaction": "down"}),
	]


func do_summon() -> Array:
	owner.hp = maxf(1.0, owner.hp - owner.hp_max * prop(3, 20) / 100.0)
	var out := super.do_summon()
	var thousand := prop(10, 856)
	var finale := prop(11, 143)
	for s in out:
		for t in owner.world.enemies_of(owner):
			if is_instance_valid(t) and absf(t.pos.x - s.pos.x) <= 400.0 and absf(t.pos.y - s.pos.y) <= 60.0:
				s.pending.append({"t": 300.0, "e": {"pct": thousand, "range_x": 500, "hits": 5, "hit_gap_ms": 120}, "target": t, "left": 5})
		s.on_expire = func(me: DnfSummon, _killed: bool) -> void:
			me.hit_area(300.0, 80.0, {"pct": finale, "reaction": "down"})
	return out
