class_name DnfPassiveObject
extends Node2D
## 原版 passiveobject（.obj）：投射物、剑气、召唤物、延迟爆炸、陷阱等。
## .obj 字段：[basic motion] 动画、[attack info] 攻击信息、[width]、[floating height]、[piercing power]、
## [layer]、[pass type]；移动速度/存活时间/多段间隔等原版写在程序或 [int data] 里，
## 这里由技能在 spawn 时用 params 指定：
##   vel: Vector3（px/s，x 为相对朝向的前进速度）   life_ms: 存活时间（默认 = 动画长度，循环动画默认 1000）
##   pierce: bool（默认 true，命中后不消失）        hit_interval_ms: 多段间隔（>0 时同一目标可重复命中）
##   max_hits: 每个目标最多命中次数（0=不限）       gravity: 重力倍率（默认 0）
##   box: [x,y,z,w,d,h] 动画没有攻击框时使用的固定攻击框
##   atk: 攻击信息 rel（默认用 obj 的 [attack info] 第一个）   pct / fixed: 威力
##   motion: 动画 rel（默认 [basic motion]）       follow_owner: 跟随施放者位移
##   hp: >0 时可被敌人攻击（冰墙、人偶、分身），打空后 on_destroyed(obj) 并消失
##   body_box: 受击 / 阻挡框（相对、朝右）；blocks_projectiles: 挡下敌方投射物；blocks_movement: 敌方角色不能穿过
##   appearance_cid: 用该职业纸娃娃外观绘制（分身），alpha: 画面透明度
## 回调（Callable）：on_hit(obj, target, dmg)、on_update(obj, dt)、on_end(obj)、on_destroyed(obj)

var owner_char  # DnfCharacter
var skill = null  # DnfSkill
var world
var cid := ""
var rel := ""
var data := {}
var ani: DnfAni
var info: DnfAttackInfo = null
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var facing := 1
var life_ms := -1.0
var t_ms := 0.0
var pierce := true
var hit_interval_ms := 0.0
var max_hits := 0
var gravity := 0.0
var box: Array = []
var follow_owner := false
## 技能 [level info] 的“大小比率 / 范围比率”：攻击框以框中心（x、纵深）和底边（高度）为基准缩放；画面同比缩放
var hittable := false
var hp := 0.0
var hp_max := 0.0
var body_box: Array = []
var blocks_projectiles := false
var blocks_movement := false
var appearance_cid := ""
var alpha := 1.0
var on_destroyed_cb: Callable
var box_scale := Vector3.ONE
var draw_scale := Vector2.ONE
var _follow_offset := Vector3.ZERO
var hit_count := {}        # target id -> 次数
var last_hit_ms := {}      # target id -> t_ms
var dead := false
var mirror_main := false     # 主动画再左右镜像画一份（原版只给左半张、另一半由程序镜像的特效；与主体同帧同步，见 AniView._draw_body）
var ghost_ms := 0.0          # >0：已消失但画面再显示这么久（DnfWorld.ghosts，只影响显示）
var hitstop_ms := 0.0
var on_hit_cb: Callable
var hit_fx := {}          # 命中特效 {ani, args}：在命中时的自身位置播放（world.play_fx）
var on_update_cb: Callable
var on_end_cb: Callable
var vars := {}

## 持续类特效（渲染层 scripts/render/buff_fx.gd 只读）：key → spec。spec = {"start": [e…], "loop": [e…], "end": [e…]}，
## e = {"ani": pvf 路径, "back": 画在本体后面, "ground": 贴地（画在所有角色下面，跟随位置）, "dy": 抬高 px, "dx": 前移 px, "args": "%d%d" 替换}。
## 技能在状态开始时 set_buff_fx、结束时 clear_buff_fx；一次性特效（受击闪光等）用 fx_once。
var buff_fx := {}
var fx_events: Array = []      # [{id, e}]，渲染层按 id 增量播放
var fx_seq := 0


func setup(o, obj_rel: String, at: Vector3, face: int, params := {}) -> void:
	owner_char = o
	world = o.world
	cid = o.cid
	rel = obj_rel
	data = DnfData.obj(cid, obj_rel) if obj_rel != "" else {}  # 空 = 没有 obj 文件的程序对象（分身等）
	pos = at
	facing = face
	var mrel: String = params.get("motion", "")
	if mrel == "":
		var ms: Array = data.get("motions", {}).get("basic motion", [])
		mrel = ms[0] if not ms.is_empty() else ""
	ani = DnfAni.new(DnfData.ani(cid, mrel) if mrel != "" else {}, mrel)
	var arel: String = params.get("atk", "")
	if arel == "":
		var ats: Array = data.get("attack_info", [])
		arel = ats[0] if not ats.is_empty() and ats[0] != null else ""
	if arel != "":
		info = DnfAttackInfo.from_file(cid, arel)
		if params.has("pct"):
			info.power(float(params["pct"]), float(params.get("fixed", 0.0)))
	var v: Vector3 = params.get("vel", Vector3.ZERO)
	vel = Vector3(v.x * facing, v.y, v.z)
	life_ms = float(params.get("life_ms", -1.0))
	if life_ms < 0.0:
		life_ms = ani.total_ms() if ani.is_valid() and not ani.loop else 1000.0
	pierce = bool(params.get("pierce", true))
	hit_interval_ms = float(params.get("hit_interval_ms", 0.0))
	max_hits = int(params.get("max_hits", 0))
	gravity = float(params.get("gravity", 0.0))
	box = params.get("box", [])
	follow_owner = bool(params.get("follow_owner", false))
	_follow_offset = pos - o.pos
	on_hit_cb = params.get("on_hit", Callable())
	hit_fx = params.get("hit_fx", {})
	on_update_cb = params.get("on_update", Callable())
	on_end_cb = params.get("on_end", Callable())
	on_destroyed_cb = params.get("on_destroyed", Callable())
	hp = float(params.get("hp", 0.0))
	hp_max = hp
	hittable = hp > 0.0
	body_box = params.get("body_box", [])
	blocks_projectiles = bool(params.get("blocks_projectiles", false))
	blocks_movement = bool(params.get("blocks_movement", false))
	appearance_cid = str(params.get("appearance_cid", ""))
	alpha = float(params.get("alpha", 1.0))
	position = Vector2(pos.x, pos.y - pos.z)
	_apply_overlay(mrel)


func step(dt: float) -> void:
	if dead:
		return
	if hitstop_ms > 0.0:
		hitstop_ms -= dt
		return
	t_ms += dt
	if ani.is_valid():
		ani.advance(dt)
	if follow_owner and owner_char != null:
		pos = owner_char.pos + _follow_offset
	else:
		var s := dt / 1000.0
		vel.z -= DnfConst.GRAVITY * gravity * s
		pos += vel * s
		if gravity > 0.0 and pos.z < 0.0:
			pos.z = 0.0
	if on_update_cb.is_valid():
		on_update_cb.call(self, dt)
	position = Vector2(pos.x, pos.y - pos.z)
	var r: Rect2 = world.stage_rect if world else Rect2()
	if t_ms >= life_ms or (world and (pos.x < r.position.x - 200.0 or pos.x > r.end.x + 200.0)):
		kill()


## 受击 / 阻挡框（世界坐标 AABB）。没有 body_box 时用 ani 当前帧的受击框。
func world_body_boxes() -> Array:
	if dead:
		return []
	var boxes: Array = []
	if not body_box.is_empty():
		boxes = [body_box]
	elif ani != null and ani.is_valid():
		boxes = ani.dmg_boxes()
	if box_scale != Vector3.ONE:
		boxes = boxes.map(func(b): return scaled_box(b, box_scale))
	return DnfBox.list_to_world(boxes, pos, facing)


## 物件被敌人攻击（只扣 HP，没有受击反应）。
func take_object_damage(dmg: int) -> void:
	if dead or not hittable:
		return
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		if on_destroyed_cb.is_valid():
			on_destroyed_cb.call(self)
		kill()


## 切换动画（原版 obj 的 [etc motion]）与攻击信息；命中记录清空。
func set_motion(motion_rel: String, atk_rel := "") -> void:
	ani = DnfAni.new(DnfData.ani(cid, motion_rel) if motion_rel != "" else {}, motion_rel)
	if atk_rel != "":
		var pct := info.power_pct if info != null else 100.0
		var fixed := info.power_fixed if info != null else 0.0
		var src := info.source if info != null else ""
		info = DnfAttackInfo.from_file(cid, atk_rel)
		info.power(pct, fixed)
		info.source = src
	hit_count.clear()
	last_hit_ms.clear()
	_apply_overlay(motion_rel)


# ------------------------------------------------------------------ 成对叠加层
## 原版物件 [etc motion] 里与主动画成对、同时叠加的发光层 / 附加层（normal + dodge、前层 / 后层……）：
## 表 res://data/obj_overlays.json：物件名 → {主动画（po/animation/ 之后的部分）: [叠加动画 或 {"m", "back", "ground"}]}。
## 进入该主动画（生成 / set_motion）时挂到 buff_fx["_overlay"]：主动画循环 → 叠加层循环；否则播一遍。只影响画面。
static var _overlay_table = null
var _overlay_seq := 0


func _apply_overlay(motion_rel: String) -> void:
	if _overlay_table == null:
		var t = JSON.parse_string(FileAccess.get_file_as_string("res://data/obj_overlays.json")) \
			if FileAccess.file_exists("res://data/obj_overlays.json") else null
		_overlay_table = t if t is Dictionary else {}
	var entry = _overlay_table.get(rel.get_file(), null)
	var key := motion_rel.trim_prefix("po/").trim_prefix("animation/")
	var list: Array = entry.get(key, []) if entry is Dictionary else []
	if list.is_empty():
		buff_fx.erase("_overlay")
		return
	var base := String(data.get("src", "")).get_base_dir()
	var es: Array = []
	for x in list:
		var d: Dictionary = x if x is Dictionary else {"m": x}
		var e := {"ani": "%s/animation/%s.ani" % [base, String(d["m"])]}
		for k in ["back", "ground", "mirror", "hold", "vflip", "sync"]:
			if d.get(k, false):
				e[k] = true
		es.append(e)
	_overlay_seq += 1   # 同一主动画重复进入时也要重播
	buff_fx["_overlay"] = {"loop" if ani.loop else "start": es, "_n": _overlay_seq}


func kill() -> void:
	if dead:
		return
	dead = true
	if on_end_cb.is_valid():
		on_end_cb.call(self)


func world_atk_boxes() -> Array:
	if dead or info == null:
		return []
	var boxes: Array = ani.atk_boxes() if ani.is_valid() else []
	if boxes.is_empty():
		boxes = [box] if not box.is_empty() else []
	if box_scale != Vector3.ONE:
		boxes = boxes.map(func(b): return scaled_box(b, box_scale))
	return DnfBox.list_to_world(boxes, pos, facing)


## 设置大小比率（1.0 = 原大）。sy / sz 省略时与 sx 相同；image=false 时只缩放判定框。
func scale_boxes(sx: float, sy := -1.0, sz := -1.0, image := true) -> void:
	box_scale = Vector3(sx, sx if sy < 0.0 else sy, sx if sz < 0.0 else sz)
	if image:
		draw_scale = Vector2(sx, sx if sz < 0.0 else sz)


static func scaled_box(b: Array, s: Vector3) -> Array:
	var cx := float(b[0]) + float(b[3]) / 2.0
	var cy := float(b[1]) + float(b[4]) / 2.0
	var w := float(b[3]) * s.x
	var d := float(b[4]) * s.y
	return [cx - w / 2.0, cy - d / 2.0, float(b[2]), w, d, float(b[5]) * s.z]


func can_hit(target) -> bool:
	var tid: int = target.get_instance_id()
	var n: int = hit_count.get(tid, 0)
	if n == 0:
		return true
	if max_hits > 0 and n >= max_hits:
		return false
	return hit_interval_ms > 0.0 and t_ms - float(last_hit_ms.get(tid, -1e9)) >= hit_interval_ms


func register_hit(target, dmg: int) -> void:
	var tid: int = target.get_instance_id()
	hit_count[tid] = int(hit_count.get(tid, 0)) + 1
	last_hit_ms[tid] = t_ms
	if not hit_fx.is_empty() and world != null:
		world.play_fx(String(hit_fx.get("ani", "")), pos, facing, hit_fx)
	if on_hit_cb.is_valid():
		on_hit_cb.call(self, target, dmg)
	if not pierce:
		kill()


# ------------------------------------------------------------------ 持续类特效（渲染用标记）
func set_buff_fx(key: String, spec: Dictionary) -> void:
	buff_fx[key] = spec


func clear_buff_fx(key: String) -> void:
	buff_fx.erase(key)


## 一次性特效：e 同 buff_fx 的条目；跟随本体播放一遍。
func fx_once(e: Dictionary) -> void:
	fx_seq += 1
	fx_events.append({"id": fx_seq, "e": e})
	if fx_events.size() > 16:
		fx_events.pop_front()
