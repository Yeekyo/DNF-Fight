class_name DnfMapObject
extends RefCounted
## 决斗场地图物件（有玩法的那部分）：陷阱、可破坏物件、妖精生成器 / 妖精。纯装饰 / 纯障碍仍由 DnfMap + MapView 静态处理。
## 数据：tools/build_reference.py MapObjBuilder 转换的原版 obj / ani / atk（DnfData.*("common", rel)，索引 mapobj_index.json）。
##
## 种类（kind_for 按原版路径 / 数据判断）：
##   spike    荆棘林地刺 floorniddle：ani 攻击框常驻，攻击信息 floorniddle.atk（[damage] 200 固定伤害、push aside 50、lift up 200）
##   status   毒沼泽毒池 poisonswamp*：[int data] 第 8 个 = 异常状态编号（2 = 中毒，编号顺序见 STATUS_ENUM）、第 9 个 = 等级、
##            第 10 个 = 几率%；脚底站进 [width] 范围（贴地）即施加。泥潭池 swamplarge 第 8 个为 −1（无状态），按原版只是地面装饰
##   fan      天空之城风扇 motorfan*：[pass type] 挡路；[int data] (2500, 200, 0, 方向)：2500 = 吹 / 停周期 ms（估：吹 2500 停 2500）、
##            200 = 风速 px/s、方向 0 = 向右吹（motorfanright，在地图左端）/ 1 = 向左吹（motorfanleft，右端）；风扇柱上的宝石可打碎（HP 估），打碎后风停、宝石换成裂纹帧
##   break    可破坏物件：[hp max]（垃圾桶 32000、竹子 25000），没写的按种类估（草丛一击即碎、财宝箱 估）；受击框 = ani 帧受击框，
##            没有时用 [width]；.act 触发器“HP ≤ N% → 粒子”；打碎后播 [etc motion] / [etc action] 破坏动作和 [destroy particle] 碎片，不再挡路
##            草丛：角色穿过时播左 / 右摇摆动作（[etc motion] 2 / 3）
##   act      只有 .act 动作脚本、没有 HP 的物件（决斗场图腾、竹墙、果子）：画 [BASE ANI]，挡路；图腾 [transparent on meet player] 1：
##            角色走到它后面时半透明
##   factory  妖精生成器：[int data] 0 = 刷新间隔 ms（迅速 15000、随机 45000）；妖精被拿走后再过一个间隔刷新
##   fairy    妖精：离地 [floating height] 50 浮动；ani 自带攻击框 + Fairy.atk（[damage reaction] none）= 触碰拾取；
##            [string data] 第 9~11 个是三档效果的提示字（迅速 Lv.15/25/35、恢复 HP / 一半 / 全满、霸体 No.3/2/1 …），随机一档
## 生存赛增益生成器 dm_generator_2（盗贼大本营）只在生存赛模式刷出急救箱 / 双刀，1 对 1 决斗不刷，只画地面图案（MapView 静态）。

## 原版 ACTIVESTATUS_* 编号（etc/activestatustable.etc 的 17 列顺序；中毒 / 灼烧 / 出血 / 感电的“每级 + 基础”伤害和减速 0.98、
## 迅速 / 祝福 1.02 的倍率与表中位置吻合）
const STATUS_ENUM := ["slow", "freeze", "poison", "stun", "curse", "blind", "lightning", "stone", "sleep", "burn",
	"weapon_break", "bleeding", "haste", "bless", "confuse", "hold", "armor_break"]
## activestatustable：[active status duration]（秒）与 [active status power 1]（每级, 基础）
const STATUS_DURATION_S := [20, 0, 7, 0, 20, 0, 15, 0, 0, 7, 0, 10, 20, 20, 0, 0, 0]
const POISON_POWER := Vector2(5.0, 1500.0)     # 中毒：总伤害 = 每级 5 × 等级 + 1500（估：对“每级, 基础”的理解）
const HASTE_PER_LV := 0.02                     # 迅速：速度 +2% / 级（估，表中 1.02）
const BLESS_PER_LV := 0.01                     # 祝福：攻击力 +1% / 级（估）
const FAIRY_BUFF_MS := 20000.0                 # 迅速 / 祝福持续 20 秒（表中 duration 20）
const HEAL_TIERS := [0.2, 0.5, 1.0]            # 恢复 HP / 恢复一半 / 全满（估：第一档 20%）
const SUPER_ARMOR_TIERS := [5000.0, 10000.0, 15000.0]   # 霸体 No.3 / 2 / 1（估）
const INVINCIBLE_TIERS := [3000.0, 5000.0, 7000.0]      # 透明（无敌）No.3 / 2 / 1（估）
const SPIKE_INTERVAL_MS := 500.0               # 同一目标两次被刺最短间隔，所有地刺共享（估）
const STATUS_INTERVAL_MS := 1000.0             # 毒池重复施加间隔（估）
const FAN_RANGE := 700.0                       # 风扇吹到的横向距离（估）
const FAN_GEM_HP := 20000.0                    # 风扇宝石 HP（估）
const BOX_HP := 10000.0                        # 天空之城财宝箱 HP（估，原版没写）
const RANDOM_FAIRIES := ["hpfairy", "mpfairy", "hpmpfairy", "superarmorfairy", "blessfairy", "invinsiblefairy", "hastefairy"]
const FAIRY_DIR := "mapobject/breakableobject/fairy/"

var world        # DnfWorld
var kind := ""
var rel := ""    # obj rel（common 数据）
var data := {}
var pos := Vector3.ZERO
var facing := 1
var ani: DnfAni
var layer := "[normal]"
var width := Vector2.ZERO
var block := false
var hittable := false
var hp := 0.0
var hp_max := 0.0
var broken := false        # 已打碎（播破坏动作，不再挡路 / 受击）
var dead := false          # 画面移除
var alpha := 1.0
var z_bias := 0            # 同一位置多个部件的绘制顺序
var parts: Array = []      # 附属部件（风扇轴 / 叶片 / 宝石），只用于画面
var t_ms := 0.0
var info: DnfAttackInfo = null
var _last_hit := {}        # 目标 id → t_ms（地刺 / 毒池）
var _trig_done := {}
var _sway_ms := 0.0
var _fairy = null          # 生成器当前的妖精
var _respawn_ms := 0.0
var tier := 0
var fairy_type := ""


## 原版物件 → 玩法种类（"" = 静态，交给 DnfMap / MapView）。
static func kind_for(obj_path: String) -> String:
	var p := obj_path.to_lower()
	if p.contains("trap/floorniddle"):
		return "spike"
	if p.contains("trap/swamp/poisonswamp"):
		return "status"
	if p.contains("trap/motorfan"):
		return "fan"
	if p.contains("fairy/hastefairyfactory") or p.contains("fairy/randomfairyfactory"):
		return "factory"
	# 竹子只有 bamboo_cut1 写了 [hp max]（25000），cut2 / cut4 和竹墙、果子一样是只有 .act 的障碍
	if p.contains("grasssunderland") or p.contains("skycastle_squarebox") or p.contains("trashcan_pvp") or p.contains("antber/bamboo_cut1"):
		return "break"
	if p.contains("pvp_totem") or p.contains("antber/bamboo") or p.contains("antber/fruit_dumi"):
		return "act"
	return ""


static func obj_rel(obj_path: String) -> String:
	var p := obj_path.to_lower()
	return p.trim_prefix("passiveobject/").trim_suffix(".obj")


func setup(w, obj_path: String, at: Vector3, k := "") -> void:
	world = w
	rel = obj_rel(obj_path)
	data = DnfData.obj("common", rel)
	kind = k if k != "" else kind_for(obj_path)
	pos = at + Vector3(0, 0, float(data.get("floating_height", 0)))
	layer = String(data.get("layer", "[normal]"))
	var wd: Array = data.get("width", [0, 0])
	width = Vector2(float(wd[0]), float(wd[1]))
	block = String(data.get("pass_type", "")) == "[do not pass]"
	set_motion(_basic_ani())
	var ats: Array = data.get("attack_info", [])
	if not ats.is_empty() and ats[0] != null:
		info = DnfAttackInfo.from_file("common", ats[0])
		info.source = rel.get_file()
		# 原版地图物件的 [damage] 写的是固定伤害（不吃攻击力）
		var raw_dmg = DnfData.atk("common", ats[0]).get("unknown", {}).get("[damage]", [])
		info.power(0.0, float(raw_dmg[0]) if raw_dmg is Array and not raw_dmg.is_empty() else 0.0)
	match kind:
		"break":
			hp_max = _break_hp()
			hp = hp_max
			hittable = true
		"fan":
			hp_max = FAN_GEM_HP
			hp = hp_max
			hittable = true
			_make_fan_parts()
		"fairy":
			tier = (w.rng.randi() % 3) if w != null else 0
			fairy_type = rel.get_file()


func _basic_ani() -> String:
	var ms: Array = data.get("motions", {}).get("basic motion", [])
	if not ms.is_empty() and ms[0] != null:
		return ms[0]
	var acts: Array = data.get("actions", {}).get("basic action", [])
	if not acts.is_empty() and acts[0] is Dictionary and acts[0].get("ani") != null:
		return acts[0]["ani"]
	return ""


func _etc_motion(i: int) -> String:
	var ms: Array = data.get("motions", {}).get("etc motion", [])
	return String(ms[i]) if i < ms.size() and ms[i] != null else ""


func set_motion(ani_rel: String, loop := -1) -> void:
	var d: Dictionary = DnfData.ani("common", ani_rel) if ani_rel != "" else {}
	if loop >= 0 and not d.is_empty():
		d = d.duplicate()
		d["loop"] = loop
	ani = DnfAni.new(d, ani_rel)


func _break_hp() -> float:
	var h = data.get("hp_max")
	if h is Array and not h.is_empty():
		return float(h[0])
	if rel.contains("grass"):
		return 1.0          # 草丛一击即碎（估）
	return BOX_HP


# ------------------------------------------------------------------ 风扇部件
func _make_fan_parts() -> void:
	# 柱子（basic）+ 轴、叶片、下 / 上宝石（[etc motion] 0~3，4/5 = 宝石裂纹）
	# 两台风扇用同一套动画（原图朝右吹），原版靠 [int data] 第 4 个方向值区分：向左吹的那台整体水平镜像
	facing = fan_dir()
	for i in 4:
		var p := DnfMapObject.new()
		p.world = world
		p.kind = "part"
		p.rel = rel
		p.pos = pos
		p.facing = facing
		p.layer = layer
		p.z_bias = i + 1
		p.set_motion(_etc_motion(i))
		parts.append(p)


## 吹风方向：[int data] 第 4 个 0 = 向右吹（motorfanright，放在地图左端 x≈69）、1 = 向左吹（motorfanleft，右端）。
func fan_dir() -> int:
	var iv: Array = data.get("int_data", [2500, 200, 0, 0])
	return -1 if iv.size() > 3 and int(iv[3]) == 1 else 1


func fan_blowing() -> bool:
	if broken:
		return false
	var iv: Array = data.get("int_data", [2500, 200, 0, 0])
	var period := maxf(1.0, float(iv[0]))
	return fmod(t_ms, period * 2.0) < period


# ------------------------------------------------------------------ 判定框
## 受击框（世界 AABB）：ani 当前帧受击框，没有时用 [width]（高 100，估）。
func body_boxes() -> Array:
	if broken or dead:
		return []
	var boxes: Array = ani.dmg_boxes() if ani != null and ani.is_valid() else []
	if boxes.is_empty() and width != Vector2.ZERO:
		boxes = [[-width.x / 2.0, -width.y / 2.0, 0, width.x, width.y, 100]]
	return DnfBox.list_to_world(boxes, pos, facing)


func atk_boxes() -> Array:
	if broken or dead or info == null or ani == null or not ani.is_valid():
		return []
	return DnfBox.list_to_world(ani.atk_boxes(), pos, facing)


## 挡路框（地图坐标 AABB，只用 x / y）。
func block_box() -> AABB:
	return AABB(Vector3(pos.x - width.x / 2.0, pos.y - width.y / 2.0, 0), Vector3(width.x, width.y, 200))


func blocks() -> bool:
	return block and not dead and (not broken or kind == "fan")   # 风扇宝石碎了柱子还在


# ------------------------------------------------------------------ 推进
func step(dt: float) -> void:
	if dead:
		return
	t_ms += dt
	if ani != null and ani.is_valid():
		ani.advance(dt)
	for p in parts:
		if p.ani != null and p.ani.is_valid() and (p.z_bias != 2 or fan_blowing()):   # 叶片只在吹风时转
			p.ani.advance(dt)
	match kind:
		"spike":
			_step_spike()
		"status":
			_step_status()
		"fan":
			_step_fan(dt)
		"break":
			_step_break(dt)
		"act":
			_step_act()
		"factory":
			_step_factory(dt)
		"fairy":
			_step_fairy()
	if broken and ani != null and ani.finished and kind != "fan":
		dead = true


func _step_spike() -> void:
	var boxes := atk_boxes()
	if boxes.is_empty():
		return
	for c in world.chars:
		var cid: int = c.get_instance_id()
		# 冷却按目标在所有地刺间共享（地刺很密，站在一簇里也只算一下）
		if world.now_ms - float(world.trap_hit_ms.get(cid, -1e9)) < SPIKE_INTERVAL_MS:
			continue
		if not world.can_hit(null, c, info) or not DnfBox.any_overlap(boxes, c.world_dmg_boxes()):
			continue
		world.trap_hit_ms[cid] = world.now_ms
		world.apply_hit(null, c, info, self)


func _step_status() -> void:
	var iv: Array = data.get("int_data", [])
	if iv.size() < 10 or int(iv[7]) < 0 or int(iv[7]) >= STATUS_ENUM.size():
		return
	var st: String = STATUS_ENUM[int(iv[7])]
	var lv := int(iv[8])
	var r := Rect2(pos.x - width.x / 2.0, pos.y - width.y / 2.0, width.x, width.y)
	for c in world.chars:
		if c.pos.z > 5.0 or not r.has_point(Vector2(c.pos.x, c.pos.y)):
			continue
		var cid: int = c.get_instance_id()
		if t_ms - float(_last_hit.get(cid, -1e9)) < STATUS_INTERVAL_MS:
			continue
		_last_hit[cid] = t_ms
		if not world.roll(float(iv[9])):
			continue
		var sec := float(STATUS_DURATION_S[int(iv[7])])
		var params := {}
		if st == "poison":
			params["level"] = lv   # DnfStatus 按 activestatustable（POISON_POWER）算总伤害、按秒分摊
		c.apply_status(st, sec * 1000.0, params, null)


func _step_fan(dt: float) -> void:
	if not fan_blowing():
		return
	var iv: Array = data.get("int_data", [2500, 200, 0, 0])
	var speed := float(iv[1]) if iv.size() > 1 else 200.0
	var dir := fan_dir()
	for c in world.chars:
		if c.state == DnfCharacter.State.GRABBED:
			continue
		var dx: float = (c.pos.x - pos.x) * dir
		if dx < 0.0 or dx > FAN_RANGE:   # 只吹风扇前方
			continue
		c.pos.x += dir * speed * dt / 1000.0


func _step_break(dt: float) -> void:
	if broken:
		return
	if rel.contains("grass"):
		_sway_ms = maxf(0.0, _sway_ms - dt)
		if _sway_ms <= 0.0:
			for c in world.chars:
				if absf(c.pos.x - pos.x) < width.x / 2.0 + 10.0 and absf(c.pos.y - pos.y) < width.y / 2.0 + 6.0 \
						and c.pos.z < 30.0 and absf(c.vel.x) > 1.0:
					set_motion(_etc_motion(1 if c.vel.x < 0.0 else 2), 0)
					_sway_ms = maxf(300.0, ani.total_ms())
					break
		elif ani.finished:
			set_motion(_basic_ani())


func _step_act() -> void:
	if int((data.get("transparent_on_meet_player", [0]) as Array)[0]) != 1:
		return
	alpha = 1.0
	for c in world.chars:   # 角色走到图腾后面（纵深更靠里、横向重叠）时半透明
		if c.pos.y < pos.y and absf(c.pos.x - pos.x) < width.x / 2.0 + 20.0 and pos.y - c.pos.y < 120.0:
			alpha = 0.5
			return


func _step_factory(dt: float) -> void:
	if _fairy != null and not _fairy.dead and not _fairy.broken:
		return
	_fairy = null
	var iv: Array = data.get("int_data", [15000])
	_respawn_ms += dt
	if _respawn_ms < float(iv[0]):
		return
	_respawn_ms = 0.0
	var name := "hastefairy"
	if rel.contains("randomfairyfactory"):
		name = RANDOM_FAIRIES[world.rng.randi() % RANDOM_FAIRIES.size()]
	var f := DnfMapObject.new()
	f.setup(world, "passiveobject/" + FAIRY_DIR + name + ".obj", Vector3(pos.x, pos.y, 0), "fairy")
	_fairy = f
	world.add_map_object(f)
	world.map_fx.emit("spawn", f, {})


func _step_fairy() -> void:
	if broken:
		return
	pos.z = float(data.get("floating_height", 50)) + sin(t_ms / 400.0) * 6.0   # 上下浮动（估）
	var boxes := atk_boxes()
	if boxes.is_empty():
		return
	for c in world.chars:
		if c.state == DnfCharacter.State.DEAD or not DnfBox.any_overlap(boxes, c.world_dmg_boxes()):
			continue
		_give_fairy(c)
		return


## 妖精效果（按 [string data] 三档）。
func _give_fairy(c) -> void:
	broken = true
	var sd: Array = data.get("string_data", [])
	var label := String(sd[8 + tier]) if sd.size() > 8 + tier and sd[8 + tier] is String else ""
	match fairy_type:
		"hastefairy":
			var lv := _fairy_level()
			var m := 1.0 + HASTE_PER_LV * lv
			c.status.add_buff("_fairy_haste", FAIRY_BUFF_MS, {"move_rate": m, "attack_rate": m, "cast_rate": m})
		"blessfairy":
			var b := BLESS_PER_LV * _fairy_level() * 100.0
			c.status.add_buff("_fairy_bless", FAIRY_BUFF_MS, {"phys_atk_pct": b, "mag_atk_pct": b})
		"hpfairy":
			c.hp = minf(c.hp_max, c.hp + c.hp_max * HEAL_TIERS[tier])
		"mpfairy":
			c.mp = minf(c.mp_max, c.mp + c.mp_max * HEAL_TIERS[tier])
		"hpmpfairy":
			c.hp = minf(c.hp_max, c.hp + c.hp_max * HEAL_TIERS[tier])
			c.mp = minf(c.mp_max, c.mp + c.mp_max * HEAL_TIERS[tier])
		"superarmorfairy":
			c.status.add_buff("_fairy_sa", SUPER_ARMOR_TIERS[tier], {"super_armor": true})
		"invinsiblefairy":
			c.invincible_ms = maxf(c.invincible_ms, INVINCIBLE_TIERS[tier])
	var d: Dictionary = sd[6] if sd.size() > 6 and sd[6] is Dictionary else {}
	if d.get("ani") != null:
		set_motion(String(d["ani"]), 0)
	else:
		dead = true
	world.map_fx.emit("fairy", self, {"target": c, "label": label, "ef": _etc_motion(0), "heart": _etc_motion(1)})


func _fairy_level() -> int:
	var iv: Array = data.get("int_data", [])
	return int(iv[9 + tier]) if iv.size() > 9 + tier else 15 + 10 * tier


# ------------------------------------------------------------------ 受击
## 被角色 / 投射物打中（物件没有防御，伤害 = DnfWorld.raw_damage）。
func take_damage(dmg: int) -> void:
	if broken or not hittable:
		return
	hp -= dmg
	world.map_fx.emit("hit", self, {})
	for i in _triggers().size():
		var tg: Dictionary = _triggers()[i]
		if not _trig_done.has(i) and tg.has("hp_le_pct") and hp <= hp_max * float(tg["hp_le_pct"]) / 100.0:
			_trig_done[i] = true
			if tg.get("particle") is Dictionary:
				world.map_fx.emit("particle", self, {"ptl": tg["particle"]})
	if hp <= 0.0:
		_break()


func _triggers() -> Array:
	var acts: Array = data.get("actions", {}).get("basic action", [])
	return acts[0].get("triggers", []) if not acts.is_empty() and acts[0] is Dictionary else []


func _break() -> void:
	hp = 0.0
	broken = true
	var ptl = data.get("destroy_particle")
	if not ptl is Dictionary:
		for x in data.get("string_data", []):
			if x is Dictionary and x.get("ptl") is Dictionary:
				ptl = x["ptl"]
				break
	if ptl is Dictionary:
		world.map_fx.emit("particle", self, {"ptl": ptl})
	world.map_fx.emit("break", self, {})
	if kind == "fan":   # 宝石换成裂纹帧，风停；柱子留着继续挡路
		broken = true
		block = true
		if parts.size() >= 4:
			parts[2].set_motion(_etc_motion(4))
			parts[3].set_motion(_etc_motion(5))
		return
	var etc_acts: Array = data.get("actions", {}).get("etc action", [])
	if not etc_acts.is_empty() and etc_acts[0] is Dictionary and etc_acts[0].get("ani") != null:
		set_motion(etc_acts[0]["ani"])   # 垃圾桶：破坏后的残骸留在原地（不挡路）
		return
	if rel.contains("grass"):
		set_motion(_etc_motion(0), 0)
		return
	dead = true
