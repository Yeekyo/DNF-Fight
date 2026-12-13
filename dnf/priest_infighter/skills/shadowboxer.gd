extends "res://dnf/priest_infighter/infighter_skill.gd"
## 35 幻影化身  指令：←→ + Space   决斗场 Lv15，CD 35s，MP 45，施放 0.5 秒
## 数值：prop(0)=lv(0)×0.001 持续 10 秒；prop(1)=lv(2) 物理攻击力 11% + prop(2)=lv(1) 11。
## 双重幻影（被动 doubleshadowboxer）：prop(1)=lv(0) 分身 +1 个；prop(0)=lv(1) 第二个分身攻击力 50%（估：按本技能威力的 50%）。
## 原版说明：生成自身的影子分身，并使其对已攻击的敌人进行追击。
## 实现：持续期间自己的攻击命中敌人（职业脚本 on_attack_hit 转发）时，每个分身依次（间隔 120ms）对该敌人追击一下
##       （obj po/shadowboxerhit 的攻击信息，程序结算）；同一目标 150ms 内只追击一次（多段技能不会成倍触发，估）。
##       分身画面：用蓝拳纸娃娃外观、半透明，同步本体动作，站在身后（估：位置）。
## 光效：character/priest/effect/animation/shadowboxer/start_01~03（出现）、body（分身身上，循环）、end_01~03 / end（消失）。

const DELAY_MS := 120.0
const THROTTLE_MS := 150.0
const OFFSETS := [Vector3(-45, -12, 0), Vector3(-80, 12, 0)]

var _until := -1.0
var _clones: Array = []
var _last := {}


func setup() -> void:
	usable_states = [DnfCharacter.State.STAY, DnfCharacter.State.MOVE, DnfCharacter.State.DASH]


func on_start() -> void:
	owner.vel = Vector3.ZERO
	owner.play_motion("buff", 0, "cast")


func _count() -> int:
	var d = passive("doubleshadowboxer")
	return 1 + (int(d.prop(1, 1.0)) if d != null else 0)


func on_ani_end() -> void:
	var ms := prop(0, 10.0) * 1000.0
	_until = owner.now_ms() + ms
	_clear_clones()
	for k in mini(_count(), OFFSETS.size()):
		_clones.append(_make_clone(OFFSETS[k], ms))
	finish()


func _make_clone(off: Vector3, ms: float) -> DnfPassiveObject:
	var p := spawn("", off, {"life_ms": ms, "appearance_cid": owner.cid, "alpha": 0.45, "motion": owner.ani_rel})
	p.vars["off"] = off
	p.vars["rel"] = owner.ani_rel
	for n in ["start_01", "start_02", "start_03"]:
		p.fx_once({"ani": fx_path("shadowboxer/" + n)})
	p.set_buff_fx("body", {"loop": [{"ani": fx_path("shadowboxer/body")}]})
	var me = self
	p.on_update_cb = func(o, _dt):
		var c = me.owner
		if String(o.vars["rel"]) != c.ani_rel:
			o.vars["rel"] = c.ani_rel
			o.ani = DnfAni.new(DnfData.ani(c.cid, c.ani_rel), c.ani_rel)
		if c.ani != null and o.ani.is_valid():
			o.ani.index = mini(c.ani.index, o.ani.frame_count() - 1)
			o.ani.t_ms = c.ani.t_ms
		o.facing = c.facing
		var of: Vector3 = o.vars["off"]
		o.pos = c.pos + Vector3(of.x * c.facing, of.y, 0.0)
	p.on_end_cb = func(o):
		for n in ["end_01", "end_02", "end_03", "end"]:
			o.world.play_fx(me.fx_path("shadowboxer/" + n), o.pos, o.facing)
	return p


func _clear_clones() -> void:
	for c in _clones:
		if c != null and not c.dead:
			c.kill()
	_clones.clear()


## 本体攻击命中（职业脚本转发）。
func on_owner_hit(target, info: DnfAttackInfo) -> void:
	if owner.now_ms() >= _until or info.source == key or not (target is DnfCharacter):
		return
	var tid: int = target.get_instance_id()
	if owner.now_ms() - float(_last.get(tid, -1e9)) < THROTTLE_MS:
		return
	_last[tid] = owner.now_ms()
	var d = passive("doubleshadowboxer")
	var o = owner
	for k in _clones.size():
		var clone = _clones[k]
		var ratio: float = 1.0 if k == 0 else (d.prop(0, 50.0) / 100.0 if d != null else 0.5)
		var a := make_info("po/attackinfo/shadowboxerhit", prop(1, 11.0) * ratio, prop(2, 11.0) * ratio)
		o.status.add_timer(DELAY_MS * (k + 1), func():
			if target.state != DnfCharacter.State.DEAD and o.world != null and clone != null and not clone.dead:
				o.world.apply_hit(o, target, a, clone))
