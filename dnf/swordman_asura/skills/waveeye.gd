extends DnfSkill
## 88 暗天波动眼（觉醒，大暗黑天）  指令：↑↑↓↓ + Z    Lv1  CD 200s  MP 1000
## 数值（level property 顺序）：prop(0)=lv(13)×0.001 持续 40 秒   prop(1)=sd(6)×0.001 天照冷却 3.5 秒
##   prop(2)=lv(12)×0.001 光翼冷却 2 秒   prop(3)=sd(8)×0.001 闪枪冷却 7 秒   prop(4)=lv(10) 降低命中率范围 700px
##   prop(5)=lv(0)×0.1 降低命中率 2.8%   prop(6)=lv(11) 降低攻速范围 200px   prop(7)=lv(1)×0.1 降低攻速 40%
##   prop(8~10)=lv(2~4) 普攻第 1~3 击魔法攻击力 72 / 79 / 86%   prop(11)=lv(5) 天照 57%   prop(12)=lv(6) 光翼 122%
##   prop(13)=lv(7) 闪枪 90%   prop(14)=lv(8) 刺轮 14%   prop(15)=lv(9) 最后天眼爆炸 252（固定伤害）
## ani：waveeyestart（400ms）→ waveeyecast（480ms）开眼；普攻 waveeyeattack1~3；变异技 waveeyeclaw / waveeyewing / waveeyespear
## obj：po/waveeyeclaw（天照：claw1 → claw2，最后一击 waveeyeclawfinal）、po/waveeyespear（闪枪：spearappear → spearattack）、
##      po/waveeyewheel（刺轮：wheelappear → wheelloop 多段）、po/waveeye（结束时 finishhit 大范围爆炸）
## 行为：开眼后 prop(0) 秒内：
##   - 自身周围 prop(6) 内的敌人攻速 −prop(7)%；prop(4) 内的敌人命中率 −prop(5)%（mods.hit_pct，进入 DnfWorld.miss_chance；
##     决斗场 [stuck rate] 0.5 → 同武器对打时 MISS 约 2.8 × 0.5 = 1.4%，再加对手武器 [stuck]）。范围为椭圆：横 prop(4)、纵深一半（估，
##     与攻速范围同一写法）；每 AURA_MS 刷新一次短时减益，离开领域后约 0.75 秒失效；
##   - 普攻 1~3 击换成 waveeyeattack，变为无属性魔法攻击（swordman_asura.gd start_attack）；
##   - 波动剑变异（估的对应关系）：爆炎 → 天照、邪光斩 → 光翼、冰刃 → 闪枪、地裂 → 刺轮，冷却换成变异技的冷却；
##   - 结束时天眼爆炸 prop(15)。开眼动作期间霸体。
## 估：变异对应关系、天照 / 闪枪出现在前方最近敌人处（找不到则身前 FRONT_X）、刺轮速度与持续、领域光效挂点。
## 画面（2026-12-14 对照录像 阿修罗.mp4 110~154s）：
##   - 领域地面圈 aurarange1（黑）/ aurarange2（白）：floor_circle 只有左上四分之一，四向镜像拼整圈，贴地跟随角色；
##     1 秒内从 0 长大后停在最后一帧保持到结束（末帧延迟 0 = 程序保持）。录像里暗圈全程保持深色，所以 aurarange1 固定黑色
##     不透明（ani 末帧 alpha 0 在本引擎会让暗圈消失）；白圈长大时的亮环另播一遍（录像 112.1~112.4s 可见，估）。
##   - 全屏变暗（原版 bottomlayer = monolayer 黑底放大到全屏）：录像量取背景亮度降到约 76%（160→121），约 0.75 秒淡入，
##     画在地图之上、角色之下（DnfCharacter.screen_dim，ScreenFx 绘制）。middlebacklayer（暗红背景条）不画：原版按不透明
##     全屏绘制会盖死地图，它的实际图层位置无法从录像确定（估）。
##   - 结束序列（录像：红眼 148.3s、裂纹 150.6s、碎裂 152.1s，碎完约 0.3 秒恢复亮度）：结束前 EYE_LEAD_MS 背景各处
##     依次睁开红眼 finisheyehorror1/2（停在睁眼帧直到碎裂）；结束前 CRACK_LEAD_MS 全屏裂纹 finishglass1/2；结束时
##     玻璃碎裂（finishglassbreak + 大 / 小碎片 + 闪光粒子，原版 ptl waveeyefinishbigglass / smallglass / flash 的数量、
##     速度、寿命），撤掉暗色遮罩。红眼位置、出现顺序、碎片中心按录像估。

const U := preload("res://dnf/swordman_asura/asura_util.gd")
const FRONT_X := 150.0
const SEEK_X := 600.0
const SEEK_Y := 120.0
const AURA_MS := 500.0
const WHEEL_SPEED := 160.0
const WHEEL_LIFE := 2000.0
const WHEEL_INTERVAL := 150.0
const DIM_ALPHA := 0.25          # 录像量取：领域期间背景亮度约 76%
const DIM_FADE_IN_MS := 750.0    # 录像量取：111.93→112.70s
const DIM_FADE_OUT_MS := 300.0   # 录像：碎裂后约 0.3 秒恢复正常亮度
const EYE_LEAD_MS := 3800.0      # 录像量取：第一只红眼 148.3s，碎裂 152.1s
const EYE_SPREAD_MS := 600.0     # 录像：约 0.6 秒内红眼陆续睁开（估）
const CRACK_LEAD_MS := 1500.0    # 录像量取：裂纹 150.6s
## 红眼的屏幕位置（800×600，录像 149.9s 帧量取的大致分布：画面上半部背景区，约 20 只，估），按出现先后排列。
const EYES := [Vector2(560, 10), Vector2(370, 10), Vector2(700, 40), Vector2(160, 30), Vector2(480, 45),
	Vector2(290, 95), Vector2(570, 105), Vector2(60, 90), Vector2(760, 110), Vector2(420, 130),
	Vector2(80, 150), Vector2(200, 175), Vector2(370, 185), Vector2(650, 175), Vector2(740, 230),
	Vector2(150, 235), Vector2(280, 245), Vector2(520, 235), Vector2(50, 275), Vector2(600, 280), Vector2(720, 285)]
const GLASS_AT := Vector2(0, 60)        # 裂纹图（rate 1.6 后约 820×445）锚点：录像 151.6s 裂纹中心约在屏幕 (380, 330)（估）
const BREAK_AT := Vector2(400, 330)     # 碎裂中心（裂纹交汇处，估）


func on_start() -> void:
	owner.vel = Vector3.ZERO
	phase = 0
	play("waveeyestart", "cast")
	owner.super_armor_ms = maxf(owner.super_armor_ms, 900.0)


func on_ani_end() -> void:
	if phase == 0:
		phase = 1
		play("waveeyecast", "cast")
		return
	_activate()
	finish()


func is_on() -> bool:
	return owner != null and owner.status.buffs.has("waveeye")


func _activate() -> void:
	var dur := prop(0, 40.0) * 1000.0
	owner.status.add_buff("waveeye", dur, {})
	owner.set_buff_fx("waveeye", {"start": _aura_fx()})
	owner.screen_dim["waveeye"] = {"color": [0, 0, 0], "alpha": DIM_ALPHA, "fade_in_ms": DIM_FADE_IN_MS, "fade_out_ms": DIM_FADE_OUT_MS}
	owner.status.add_timer(AURA_MS, _aura)
	owner.status.add_timer(maxf(0.0, dur - EYE_LEAD_MS), _eyes)
	owner.status.add_timer(maxf(0.0, dur - CRACK_LEAD_MS), _cracks)
	owner.status.add_timer(dur, _finish)


## 领域地面圈：四个象限（mirror 左右、vflip 上下）× 黑圈 / 白圈，长大后停在最后一帧（hold）；另播一遍不透明的白色亮环。
func _aura_fx() -> Array:
	var out: Array = []
	for q in [[false, false], [true, false], [false, true], [true, true]]:
		out.append({"ani": U.FX + "waveeye/aurarange1.ani", "ground": true, "hold": true, "mirror": q[0], "vflip": q[1],
			"rgba": [0, 0, 0, 255]})
		out.append({"ani": U.FX + "waveeye/aurarange2.ani", "ground": true, "hold": true, "mirror": q[0], "vflip": q[1]})
		out.append({"ani": U.FX + "waveeye/aurarange2.ani", "ground": true, "mirror": q[0], "vflip": q[1],
			"rgba": [255, 255, 255, 255]})
	return out


## 结束前：背景各处依次睁开红眼（eye_none 底图 + eye_ldodge 叠加发光），停在睁眼帧直到碎裂。
func _eyes() -> void:
	if not is_on() or owner.world == null or owner.state == DnfCharacter.State.DEAD:
		return
	for i in EYES.size():
		var delay := EYE_SPREAD_MS * float(i) / float(EYES.size())
		var o := {"layer": "back", "delay_ms": delay, "life_ms": EYE_LEAD_MS - delay + 100.0}
		owner.world.play_screen_fx(U.PO + "waveeye/finisheyehorror2.ani", EYES[i], o)
		owner.world.play_screen_fx(U.PO + "waveeye/finisheyehorror1.ani", EYES[i], o)


## 结束前：全屏玻璃裂纹（finishglass1 普通 + finishglass2 叠加发光），保持到碎裂。
func _cracks() -> void:
	if not is_on() or owner.world == null or owner.state == DnfCharacter.State.DEAD:
		return
	for a in ["finishglass1.ani", "finishglass2.ani"]:
		owner.world.play_screen_fx(U.PO + "waveeye/" + a, GLASS_AT, {"life_ms": CRACK_LEAD_MS + 50.0})


## 结束：玻璃碎裂。数量 / 速度 / 寿命 / 透明度取原版 ptl（waveeyefinishbigglass / smallglass：各 15 个，速度 900±150，
## 寿命 700ms，透明度 100→42%，生成范围 450×150；waveeyefinishflash：300ms 内生成，寿命 700ms，范围 640×400，重力 90）。
func _shatter() -> void:
	var w: DnfWorld = owner.world
	var base := U.PO + "waveeye/"
	w.play_screen_fx(base + "finishglassbreak.ani", BREAK_AT)
	var big: Array = []
	for i in 6:
		big.append(base + "finishglassbigparticle%d.ani" % (i + 1))
	var small: Array = []
	for i in 4:
		small.append(base + "finishglasssmallparticle%d.ani" % (i + 1))
	w.play_screen_fx("", BREAK_AT, {"burst": {"anis": big, "count": 15, "area": [450, 150], "speed": [750, 1050],
		"life_ms": 700.0, "fade": [1.0, 0.42], "gravity": 400.0}})   # 重力：录像碎片向下落（估）
	w.play_screen_fx("", BREAK_AT, {"burst": {"anis": small, "count": 15, "area": [450, 150], "speed": [750, 1050],
		"life_ms": 700.0, "fade": [1.0, 0.42], "gravity": 400.0}})
	w.play_screen_fx("", Vector2(400, 300), {"burst": {"anis": [base + "finishflashparticle1.ani", base + "finishflashparticle2.ani"],
		"count": 12, "area": [640, 400], "speed": [0, 150], "gravity": 90.0, "life_ms": 700.0, "delay_ms": 300.0}})   # 数量估


## 领域：周围的敌人攻速降低、命中率降低（每 AURA_MS 刷新一次短时减益）。
func _aura() -> void:
	if not is_on():
		return
	var r := prop(6, 200.0)
	for t in U.enemies_in(owner, owner.pos, r, r * 0.5):
		t.status.add_buff("waveeye_slow", AURA_MS * 1.5, {"attack_rate": 1.0 - prop(7, 40.0) / 100.0}, true)
	var rh := prop(4, 700.0)
	for t in U.enemies_in(owner, owner.pos, rh, rh * 0.5):
		t.status.add_buff("waveeye_blind", AURA_MS * 1.5, {"hit_pct": -prop(5, 2.8)}, true)
	owner.status.add_timer(AURA_MS, _aura)


func _finish() -> void:
	owner.clear_buff_fx("waveeye")
	owner.screen_dim.erase("waveeye")
	if owner.world == null or owner.state == DnfCharacter.State.DEAD:
		return
	_shatter()
	spawn("po/waveeye", Vector3.ZERO, {"motion": "po/animation/waveeye/finishhit", "pct": 0.0,
		"fixed": prop(15, 252.0), "max_hits": 1})
	for a in ["finisheye1.ani", "finisheye2.ani", "finisheyelight.ani"]:
		owner.world.play_fx(U.PO + "waveeye/" + a, owner.pos, owner.facing, {})


# ------------------------------------------------------------------ 波动剑变异（由 wave_cast.gd / normalwave.gd 调用）
func variant_start(sk, kind: String) -> void:
	sk.owner.vel = Vector3.ZERO
	match kind:
		"claw":
			sk.cooldown_ms = prop(1, 3.5) * 1000.0
			sk.play("waveeyeclaw", "cast")
		"wing":
			sk.cooldown_ms = prop(2, 2.0) * 1000.0
			sk.play("waveeyewing")
			sk.set_attack("attackinfo/waveeyewing", prop(12, 122.0))
		"spear":
			sk.cooldown_ms = prop(3, 7.0) * 1000.0
			sk.play("waveeyespear", "cast")
		"wheel":
			sk.play("wave", "cast")
	sk.vars["eye_done"] = false


func variant_update(sk, kind: String, _dt: float) -> void:
	if kind == "wheel" and sk.owner.ani.index == 0 and sk.t_ms >= float(sk.data.get("casting_time_ms", 200.0)):
		sk.owner.ani.set_frame(1)


func variant_frame(sk, kind: String, i: int, _f: Dictionary) -> void:
	if sk.vars.get("eye_done", false):
		return
	var at_frame := {"claw": 2, "spear": 2, "wheel": 3}
	if not at_frame.has(kind) or i != at_frame[kind]:
		return
	sk.vars["eye_done"] = true
	match kind:
		"claw":
			var c: DnfPassiveObject = U.spawn_at(sk, "po/waveeyeclaw", _target_pos(), {"motion": "po/animation/waveeye/claw1",
				"pct": prop(11, 57.0), "life_ms": 1000.0, "max_hits": 1,
				"on_update": func(o, _dt): _claw2(o)})
			c.vars["final"] = false
		"spear":
			U.spawn_at(sk, "po/waveeyespear", _target_pos(), {"motion": "po/animation/waveeye/spearappear",
				"pct": prop(13, 90.0), "life_ms": 450.0, "max_hits": 1,
				"on_update": func(o, _dt): _spear(o)})
		"wheel":
			var w: DnfPassiveObject = sk.spawn("po/waveeyewheel", Vector3(80, 0, 40), {"motion": "po/animation/waveeye/wheelappear",
				"atk": "po/attackinfo/waveeyewheelmove", "pct": prop(14, 14.0), "vel": Vector3(WHEEL_SPEED, 0, 0),
				"life_ms": WHEEL_LIFE, "hit_interval_ms": WHEEL_INTERVAL,
				"on_update": func(o, _dt): _wheel(o)})
			w.vars["loop"] = false


func variant_next(_sk, _kind: String) -> bool:
	return false


func _claw2(o) -> void:
	if o.ani.finished and not o.vars.get("final", false):
		o.vars["final"] = true
		o.set_motion("po/animation/waveeye/claw2", "po/attackinfo/waveeyeclawfinal")


func _spear(o) -> void:
	if o.ani.finished and not o.vars.get("attack", false):
		o.vars["attack"] = true
		o.set_motion("po/animation/waveeye/spearattack")


func _wheel(o) -> void:
	if o.ani.finished and not o.vars.get("loop", false):
		o.vars["loop"] = true
		o.set_motion("po/animation/waveeye/wheelloop", "po/attackinfo/waveeyewheelstay")


## 天照 / 闪枪出现位置：前方最近的敌人，找不到时身前 FRONT_X。
func _target_pos() -> Vector3:
	var best = null
	var bd := INF
	for t in owner.world.enemies_of(owner):
		if t.state == DnfCharacter.State.DEAD:
			continue
		var dx: float = (t.pos.x - owner.pos.x) * owner.facing
		if dx < -20.0 or dx > SEEK_X or absf(t.pos.y - owner.pos.y) > SEEK_Y:
			continue
		if dx < bd:
			bd = dx
			best = t
	if best != null:
		return Vector3(best.pos.x, best.pos.y, 0)
	return owner.pos + Vector3(FRONT_X * owner.facing, 0, -owner.pos.z)
