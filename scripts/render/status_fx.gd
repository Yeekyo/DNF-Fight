class_name StatusFx
extends Node2D
## 异常状态的画面表现。AniView 的子节点（原点 = 角色脚底，随朝向镜像），只读 DnfStatus，不改逻辑。
##
## 原版做法（逻辑在 exe 里；同一套引擎接口在 PVF 的 sqr 脚本里可以看到）：
##   1) 角色“效果层”：CNRDAnimation::setEffectLayer(开, 混合方式, 颜色, 透明度)，把当前帧（跳过 LINEARDODGE 图层）
##      按颜色再画一遍：DODGE = 颜色减淡，NONE = 纯色覆盖，MONOCHROME = 单色剪影。不是对整张图乘色。
##      - 冰冻：DODGE 蓝 (0,0,255)，透明度 259→210 每 800ms 循环
##        （sqr/character/atmage/tundrasoul/ap_atmage_tundrasoulcs.nut，冰冻状态下的效果层）
##      - 感电：MONOCHROME 白 / 黑剪影交替，sq_GetShuttleValue(0, 8, t, 40) < 4 时白
##        （sqr/character/atmage/lightningwall/ap_lightningwall.nut，电击定身）
##      - NONE 纯色覆盖的用法：sqr/appendage/character/ap_avenger_effect.nut（黑色 200→50 渐隐）
##   2) 状态动画 common/activestatus/animation/*.ani：冰块、眩晕星星、火焰、感电火花、减速弹簧、束缚光环、流血、失明……
##      粒子 common/activestatus/particle/*.ptl：毒泡上升（poisonparticle）、诅咒（curseparticle）、冰碎片（freezeparticle）。
##      中毒的素材（poison1/poison2 毒泡、毒液）是紫色的——中毒是紫色，不是绿色。
## 其余状态用哪种混合 / 什么颜色写在 exe 里，没有数据，按 60 版画面估（标“估”）。

enum Mode { NONE = 0, DODGE = 1, MONO = 5, GRAY = 7 }

const DIR := "common/activestatus/animation/"
## 挂点高度按角色当前帧受击框顶部 top 算（原版按对象高度，具体比例在 exe 里，估）：
##   头部 = top − 18（眩晕星星绕头、失明遮眼、睡眠 / 混乱在头上），身体中部 = top × 0.55（流血）；
##   冰块素材按约 150 高的对象画（第 3 帧 195 高），按 top / 150 缩放。
const HEAD_DZ := 18.0                 # 估
const MID_K := 0.55                   # 估
const ICE_H := 150.0                  # 估
const SHOCK_MS := 500.0               # 估：感电追加伤害后黑白闪烁的时长（activestatustable [lightning time per number] 500）
## 状态 → [ani, 挂点]。挂点 0 = 脚底，1 = 身体中部，2 = 头顶。
const ANIS := {
	"freeze": ["freeze1.ani", 0],
	"stone": ["stonecurse.ani", 0],
	"stun": ["stun1.ani", 2],
	"slow": ["slow.ani", 0],
	"hold": ["hold.ani", 0],
	"lightning": ["lightning.ani", 0],
	"burn": ["activestatus_burndamage_effect.ani", 0],
	"bleeding": ["bleeding.ani", 1],
	"blind": ["blind1.ani", 2],
	"sleep": ["sleep.ani", 2],
	"confuse": ["confuse.ani", 2],
}
const SHADER := """
shader_type canvas_item;
uniform int mode = 0;
uniform vec4 fx_color = vec4(0.0);
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	if (mode == 1) {
		vec3 k = fx_color.rgb * fx_color.a;
		c.rgb = min(c.rgb / max(vec3(1.0) - k, vec3(0.001)), vec3(1.0));
	} else if (mode == 7) {
		float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		c.rgb = mix(c.rgb, vec3(g) * fx_color.rgb, clamp(fx_color.a, 0.0, 1.0));
	} else {
		c.rgb = mix(c.rgb, fx_color.rgb, clamp(fx_color.a, 0.0, 1.0));
	}
	COLOR = c;
}
"""

static var _shader: Shader

var mat: ShaderMaterial
var active := false                   # 本帧是否有效果层（AniView 据此给图层换材质）
var _t := 0.0
var _anis := {}                       # kind → AniView
var _parts: Array = []                # [{node, t, life, x, z, vz, amp, period, vx, gravity}]
var _emit := {}                       # kind → 累计的发射量
var _shock := 0.0
var _last_hp := -1.0
var _was_frozen := false
var _ice_scale := 1.0


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = _shader


## 每帧由 AniView 调用。src = DnfCharacter，st = DnfStatus。
func update(src, st, delta: float) -> void:
	var dt := delta * 1000.0
	_t += dt
	var fx: Dictionary = st.effects
	# 感电：带感电时掉血（追加伤害）→ 黑白闪烁
	var hp := float(src.get("hp")) if src.get("hp") != null else 0.0
	if fx.has("lightning") and _last_hp >= 0.0 and hp < _last_hp:
		_shock = SHOCK_MS
	_last_hp = hp
	_shock = maxf(0.0, _shock - dt) if fx.has("lightning") else 0.0
	_update_layer(fx, src.get("effect_layer"))
	_update_anis(fx, _top(src))
	var frozen := fx.has("freeze")
	if _was_frozen and not frozen:
		_freeze_break()
	_was_frozen = frozen
	if fx.has("poison"):
		_emit_particles("poison", dt, 8.0)
	if fx.has("curse"):
		_emit_particles("curse", dt, 5.0)
	_update_particles(dt)


# ------------------------------------------------------------------ 效果层
func _update_layer(fx: Dictionary, skill_layer = null) -> void:
	var m := -1
	var col := Color(0, 0, 0, 0)
	if fx.has("stone"):
		m = Mode.GRAY; col = Color(0.85, 0.85, 0.85, 1.0)                      # 估
	elif fx.has("freeze"):
		m = Mode.DODGE; col = Color(0, 0, 1, lerpf(259.0, 210.0, fmod(_t, 800.0) / 800.0) / 255.0)
	elif _shock > 0.0:
		m = Mode.MONO; col = Color.WHITE if _shuttle(0.0, 8.0, _t, 40.0) < 4.0 else Color.BLACK
		col.a = 1.0
	elif fx.has("burn"):
		m = Mode.DODGE; col = Color8(255, 70, 0); col.a = _shuttle(60.0, 160.0, _t, 250.0) / 255.0  # 估
	elif fx.has("poison"):
		m = Mode.NONE; col = Color8(150, 40, 210); col.a = _shuttle(40.0, 110.0, _t, 500.0) / 255.0  # 估
	elif fx.has("bleeding"):
		m = Mode.NONE; col = Color8(190, 0, 0); col.a = _shuttle(0.0, 90.0, _t, 300.0) / 255.0     # 估
	elif fx.has("curse"):
		m = Mode.NONE; col = Color8(40, 0, 60); col.a = 90.0 / 255.0                           # 估
	if m < 0 and skill_layer is Dictionary and not skill_layer.is_empty():   # 技能常驻效果层（异常状态优先）
		m = int(skill_layer.get("mode", Mode.NONE))
		col = skill_layer.get("color", Color.WHITE)
		col.a = float(skill_layer.get("alpha", 1.0))
	active = m >= 0
	if active:
		mat.set_shader_parameter("mode", m)
		mat.set_shader_parameter("fx_color", col)


## 原版 sq_GetShuttleValue(a, b, t, 周期)：在 a、b 之间往返，单程 period 毫秒。
static func _shuttle(a: float, b: float, t: float, period: float) -> float:
	var u := fmod(t, period * 2.0) / period
	return lerpf(a, b, u if u <= 1.0 else 2.0 - u)


# ------------------------------------------------------------------ 状态动画
func _update_anis(fx: Dictionary, top: float) -> void:
	for kind in ANIS:
		var on: bool = fx.has(kind)
		var v: AniView = _anis.get(kind)
		if on and v == null:
			v = _make_ani(DIR + ANIS[kind][0])
			if v == null:
				continue
			if kind == "freeze":
				_ice_scale = clampf(top / ICE_H, 0.4, 1.2)
				v.draw_scale = Vector2.ONE * _ice_scale
			add_child(v)
			_anis[kind] = v
		elif not on and v != null:
			v.queue_free()
			_anis.erase(kind)
		if on and v != null:
			var hz: float = [0.0, top * MID_K, top - HEAD_DZ][int(ANIS[kind][1])]
			v.position = Vector2(0, -hz)


## 角色当前帧受击框顶部高度（相对脚底）；没有受击框时按 90 估。
static func _top(src) -> float:
	var a = src.get("ani")
	var top := 0.0
	if a != null and a.is_valid():
		for b in a.frame().get("dmg", []):
			top = maxf(top, float(b[2]) + float(b[5]))
	return top if top > 0.0 else 90.0


func _make_ani(path: String) -> AniView:
	var d := AniLib.load_raw(path)
	if d.is_empty():
		return null
	var v := AniView.new()
	v.autoplay = true
	v.play_data(d)
	return v


## 冰冻结束：冰块碎裂（freeze3）+ 冰碎片四散（freezeparticle.ptl：一次 60 个以内、重力 600、寿命 1000ms；这里取 16 个）。
func _freeze_break() -> void:
	var v := _make_ani(DIR + "freeze3.ani")
	if v != null:
		v.free_on_end = true
		v.draw_scale = Vector2.ONE * _ice_scale
		add_child(v)
	for i in 16:
		var a := randf() * TAU
		_spawn_part(DIR + ("freezeparticle1.ani" if i % 4 == 0 else "freezeparticle2.ani"),
			randf_range(-40, 40), randf_range(20, 100), 1000.0,
			{"vx": cos(a) * 150.0, "vz": 80.0 + sin(a) * 80.0, "gravity": 600.0})


# ------------------------------------------------------------------ 粒子
## poisonparticle.ptl：每秒 8 个，区域 60×110（高），z 向上 20~30/s，x 正弦摆动幅度 1~7、周期 1~2s，寿命 1600ms。
## curseparticle.ptl：每秒 5 个，区域 80×90，z 向下 5~15/s，寿命 2000ms。
func _emit_particles(kind: String, dt: float, per_sec: float) -> void:
	_emit[kind] = float(_emit.get(kind, 0.0)) + per_sec * dt / 1000.0
	while _emit[kind] >= 1.0:
		_emit[kind] -= 1.0
		if kind == "poison":
			_spawn_part(DIR + ("poisonparticle1.ani" if randi() % 2 == 0 else "poisonparticle2.ani"),
				randf_range(-30, 30), randf_range(0, 110), 1600.0,
				{"vz": randf_range(20, 30), "amp": randf_range(1, 7), "period": randf_range(1000, 2000)})
		else:
			_spawn_part(DIR + "curse.ani", randf_range(-40, 40), randf_range(0, 90), 2000.0,
				{"vz": -randf_range(5, 15), "alpha": 0.5})


func _spawn_part(path: String, x: float, z: float, life: float, p: Dictionary) -> void:
	var v := _make_ani(path)
	if v == null:
		return
	v.position = Vector2(x, -z)
	v.modulate.a = float(p.get("alpha", 1.0))
	add_child(v)
	_parts.append({"node": v, "t": 0.0, "life": life, "x": x, "z": z, "vx": float(p.get("vx", 0.0)),
		"vz": float(p.get("vz", 0.0)), "gravity": float(p.get("gravity", 0.0)),
		"amp": float(p.get("amp", 0.0)), "period": float(p.get("period", 1000.0))})


func _update_particles(dt: float) -> void:
	var s := dt / 1000.0
	for p in _parts.duplicate():
		var v: AniView = p["node"]
		p["t"] += dt
		if p["t"] >= p["life"] or not is_instance_valid(v):
			if is_instance_valid(v):
				v.queue_free()
			_parts.erase(p)
			continue
		p["vz"] -= p["gravity"] * s
		p["x"] += p["vx"] * s
		p["z"] += p["vz"] * s
		if p["gravity"] > 0.0 and p["z"] < 0.0:   # [landing type] vanish
			p["t"] = p["life"]
		var wob: float = p["amp"] * sin(TAU * p["t"] / p["period"])
		v.position = Vector2(p["x"] + wob, -p["z"])
