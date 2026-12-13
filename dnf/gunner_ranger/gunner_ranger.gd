extends DnfCharacter
## 漫游枪手（男神枪手 growtype 1，武器：左轮 revolver，觉醒：枪神）职业脚本。
##
## 与内核默认实现的差异（内核默认是“近战普攻连段”，对枪手不适用）：
##   1) 普攻 = 左轮射击（投射物）。X 每按一次开一枪，按住 X 连射；按住 ↑/↓ 时为上射/下射
##      （attack{1,2}shootup / shootdown）。弹夹打空后自动换弹（reload.ani）。
##      attack1/attack2 是左右两把枪的两个架势：第 1 发 attack1（拔枪 100ms 后开火），第 2 发 attack2
##      （另一只手拔枪，第 3 帧开火），之后两个架势交替、直接从开火帧开始（快速连射）。
##      两个 ani 的最后一帧都是 10000ms 保持帧：由程序控制“开火后延迟”和“等待下一次 X”。
##      平射子弹用 chr [attack info] 的 attack1/attack2.atk（左轮特色：[down] 击倒，damage bonus -30/-20）；
##      上射/下射子弹用 upbulletrevolver/downbulletrevolver.obj（BulletRevolver.atk，[pvp] damage bonus -12）。
##      平射子弹在 z≈44~84 飞行，打不到躺地目标（原版也是这样：倒地追击要用下射）。
##   2) 跳攻 = 跳射：空中按 X 向斜下方开枪（jumpbulletrevolver.obj），左右手交替（jumpattackright/left），
##      每发子弹会让身体短暂滞空；一次跳跃最多 JUMP_SHOT_LIMIT 发（空中射击 buff 增加）。
##   3) 跑攻 = 滑铲（dashattack.[pvp].ani，全程有攻击框），滑行距离更长；浮空铲 buff 期间提高浮空力。
##   4) 远程格挡（bulletguard）：见 bulletguard.gd 的受击前钩子。
##   5) 给技能用的工具：fire_bullet()（投射物子弹）、area_hit()（即时范围判定，乱射/觉醒）、
##      add_timer()/set_buff()（限时 buff）、shoot_basic()（快速拔枪复用普攻射击）。
##   左轮被动：reducerevolverdelay → mods.revolver_delay_reduce（开火后延迟 -%），
##             reducerevolverreload → mods.revolver_reload_pct（换弹速度 +%）。
##   银弹：mods.silver_bullets（剩余发数）/ silver_pct —— 普攻与跳射子弹命中时追加光属性魔法伤害。

const BULLET_OBJ := "po/upbulletrevolver"        # 平射/上射共用对象（bulletpistol.ani 自带攻击框）
const DOWN_BULLET_OBJ := "po/downbulletrevolver"
const JUMP_BULLET_OBJ := "po/jumpbulletrevolver"
## 枪口火光 / 命中火花（原版程序在子弹生成点 / 命中点生成；图片 shooteffect/pistol%d%d：04 普通橙黄、03 白（银弹））
const FX := "character/gunner/effect/animation/"
## 火光锚点（画面上的枪口，按各开火帧的枪口像素估；子弹仍从 MUZZLE / JUMP_MUZZLE 生成）
const MUZZLE_FX := {"0": Vector3(28, 0, 100), "1": Vector3(42, 0, 112), "0up": Vector3(60, 0, 125), "1up": Vector3(88, 0, 112),
	"0down": Vector3(78, 0, 85), "1down": Vector3(78, 0, 85), "jump": Vector3(52, 0, 85)}
const BULLET_SPEED := 1500.0        # 估：左轮子弹速度 px/s（原版写在程序里）
const BULLET_RANGE := 600.0         # 估：射程 px
const MUZZLE := Vector3(30, 0, 78)  # 估：枪口相对位置（attack1 武器攻击框 z 51~112）
const AIM_UP := Vector3(1, 0, 0.7)        # 估：上射方向
const AIM_DOWN := Vector3(1, 0, -0.55)    # 估：下射方向
const SHOT_DELAY_MS := 200.0        # 估：开火后到可以开下一枪的延迟（左轮精通 -30%）
const SHOT_IDLE_MS := 250.0         # 估：延迟结束后等待下一次 X 的时间，超时收枪
const CLIP_SIZE := 6                # 估：左轮弹夹
const JUMP_SHOT_LIMIT := 5          # 估：一次跳跃的跳射上限（空中射击 +prop(2)）
const JUMP_SHOT_DELAY_MS := 110.0   # 估
const JUMP_SHOT_IDLE_MS := 220.0    # 估
const JUMP_MUZZLE := Vector3(30, 0, 60)   # 估
const JUMP_AIM := Vector3(1, 0, -0.9)     # 估：跳射斜向下
const JUMP_HANG_GRAVITY := 0.55     # 估：跳射中的重力倍率（滞空感）
const JUMP_HANG_GRAVITY_BUFF := 0.3 # 估：空中射击 buff 期间
const JUMP_SHOT_HOP := 60.0         # 估：每发跳射给的向上速度下限 px/s
const DASH_ATTACK_SPEED := 480.0    # 估：滑铲初速 px/s（地面摩擦减速）

# ---- 普攻射击状态
var shot_count := 0         # 本弹夹已开枪数
var shot_fired := true      # 当前动作是否已开火
var shot_fire_frame := -1
var shot_at_ms := 0.0
var shot_aim := ""          # "" / "up" / "down"
var reloading := false
# ---- 跳射
var jump_shots := 0
var _jump_phase := 0        # 0 射击动作中 / 1 保持（等下一发）/ 2 收枪
var _jshot_at := 0.0
# ---- 计时器：[{ms, cb, key}]


# ================================================================== 普攻：左轮射击
func start_attack(i: int) -> void:
	state = State.ATTACK
	state_ms = 0.0
	combo_index = i
	attack_queued = false
	if i == 0:
		shot_count = 0
		reloading = false
	var ax := inp.axis_x()
	if ax != 0:
		facing = ax
	vel.x = 0.0
	vel.y = 0.0
	cur_atk = null
	shot_aim = "up" if inp.is_held(DnfInput.Key.UP) else ("down" if inp.is_held(DnfInput.Key.DOWN) else "")
	var stance := i % 2
	var rel := ""
	var start := 0
	var fire := 0
	if shot_aim != "":
		rel = "animation/attack%dshoot%s" % [stance + 1, shot_aim]
		start = 1
		fire = 1
	else:
		rel = "animation/attack%d" % (stance + 1)
		fire = 1 if stance == 0 else 3
		start = 0 if i < 2 else fire
	shot_fired = true  # 防止 play_ani 的第 0 帧回调误开火
	play_ani(rel, "attack")
	cur_atk = null     # ani 里的武器攻击框只是枪口位置，不作为近战判定
	shot_fire_frame = fire
	shot_fired = false
	if start > 0:
		ani.set_frame(start)
	if start == fire:
		_shoot()


func _on_frame(i: int) -> void:
	super._on_frame(i)
	if state == State.ATTACK and not reloading and not shot_fired and i == shot_fire_frame:
		_shoot()


func shot_delay_ms() -> float:
	return SHOT_DELAY_MS * (1.0 - float(mods.get("revolver_delay_reduce", 0.0)) / 100.0) / maxf(0.1, rate("attack"))


func _shoot() -> void:
	shot_fired = true
	shot_at_ms = inp.now_ms
	shot_count += 1
	shoot_basic(combo_index % 2, shot_aim, "attack%d" % (combo_index % 2 + 1))


## 开一枪普攻子弹（快速拔枪也用）。stance 0/1 = attack1/attack2，aim = ""/"up"/"down"。
func shoot_basic(stance: int, aim: String, source: String) -> DnfPassiveObject:
	var obj := BULLET_OBJ
	var dir := Vector3(1, 0, 0)
	var params := {}
	match aim:
		"up":
			dir = AIM_UP
		"down":
			obj = DOWN_BULLET_OBJ
			dir = AIM_DOWN
		_:
			params["atk"] = attack_info_rel("attack", stance)
	params["spawn_fx"] = {"ani": FX + ("shooteffect/downpistol.ani" if aim == "down" else "shooteffect/uppistol.ani"), "args": muzzle_args(),
		"offset": MUZZLE_FX.get("%d%s" % [stance, aim], MUZZLE)}
	params["hit_fx"] = {"ani": FX + ("hiteffect/downdefault.ani" if aim == "down" else "hiteffect/updefault.ani")}
	var b := fire_bullet(obj, MUZZLE, dir, params)
	_apply_basic_power(b.info, source)
	_load_silver(b)
	return b


func _apply_basic_power(info: DnfAttackInfo, source: String) -> void:
	if info == null:
		return
	info.source = source
	info.power_pct = (100.0 + info.damage_bonus) * (1.0 + float(mods.get("basic_attack_pct", 0.0)) / 100.0)


func _attack_control() -> void:
	if _try_skills():
		return
	if inp.pressed(DnfInput.Key.ATTACK):
		inp.consume(DnfInput.Key.ATTACK)
		attack_queued = true
	if reloading or not shot_fired:
		return
	var since := inp.now_ms - shot_at_ms
	if since < shot_delay_ms():
		return
	if shot_count >= CLIP_SIZE:
		_start_reload()
	elif attack_queued or inp.is_held(DnfInput.Key.ATTACK):
		start_attack(combo_index + 1)
	elif since >= shot_delay_ms() + SHOT_IDLE_MS:
		to_state(State.STAY)


func _start_reload() -> void:
	reloading = true
	attack_queued = false
	play_ani("animation/reload", "attack")
	ani.speed *= 1.0 + float(mods.get("revolver_reload_pct", 0.0)) / 100.0
	cur_atk = null


func _on_ani_end() -> void:
	match state:
		State.ATTACK:
			reloading = false
			shot_count = 0
			to_state(State.STAY)
		State.JUMP_ATTACK:
			if _jump_phase == 0:
				_jump_phase = 1
				play_ani("animation/jumpattackready", "none")  # 保持帧：等下一发
				cur_atk = null
			else:
				_resume_jump_fall()
		_:
			super._on_ani_end()


# ================================================================== 跳射
func start_jump_attack() -> void:
	state = State.JUMP_ATTACK
	state_ms = 0.0
	jump_attack_used = true
	jump_shots = 0
	_jump_shoot()


func jump_shot_limit() -> int:
	return JUMP_SHOT_LIMIT + int(mods.get("jump_shot_extra", 0))


func _jump_shoot() -> void:
	jump_shots += 1
	_jump_phase = 0
	play_ani("animation/jumpattackright" if jump_shots % 2 == 1 else "animation/jumpattackleft", "attack")
	cur_atk = null
	var b := fire_bullet(JUMP_BULLET_OBJ, JUMP_MUZZLE, JUMP_AIM, {
		"spawn_fx": {"ani": FX + "shooteffect/jumppistol.ani", "args": muzzle_args(), "offset": MUZZLE_FX["jump"]},
		"hit_fx": {"ani": FX + "hiteffect/downdefault.ani"}})
	_apply_basic_power(b.info, "jumpattack")
	if b.info != null:
		b.info.power_pct *= 1.0 + float(mods.get("jump_shot_pct", 0.0)) / 100.0
	_load_silver(b)
	vel.z = maxf(vel.z, JUMP_SHOT_HOP)
	gravity_scale = JUMP_HANG_GRAVITY_BUFF if mods.has("jump_shot_extra") else JUMP_HANG_GRAVITY
	_jshot_at = inp.now_ms


func _jump_attack_control() -> void:
	if _try_skills():
		return
	var since := inp.now_ms - _jshot_at
	if _jump_phase < 2 and inp.pressed(DnfInput.Key.ATTACK) and since >= JUMP_SHOT_DELAY_MS:
		inp.consume(DnfInput.Key.ATTACK)
		if jump_shots < jump_shot_limit():
			_jump_shoot()
			return
	if _jump_phase == 1 and since >= JUMP_SHOT_DELAY_MS + JUMP_SHOT_IDLE_MS:
		_jump_phase = 2
		gravity_scale = 1.0
		play_ani("animation/jumpattackend", "attack")
		cur_atk = null


func _resume_jump_fall() -> void:
	gravity_scale = 1.0
	super._resume_jump_fall()


func _update_state(dt: float) -> void:
	if state == State.JUMP_ATTACK:
		_jump_attack_control()
		return
	super._update_state(dt)


# ================================================================== 跑攻：滑铲
func start_dash_attack() -> void:
	super.start_dash_attack()
	vel.x = facing * DASH_ATTACK_SPEED
	var lift_pct := float(mods.get("sliding_lift_pct", 0.0))
	if lift_pct > 0.0 and cur_atk != null:
		# 浮空铲 buff：滑铲命中的敌人浮空（浮空力 × 比率，方向改为挑起）
		cur_atk.lift_up = maxf(cur_atk.lift_up, 150.0) * lift_pct / 100.0
		cur_atk.direction = "lift_up"


# ================================================================== 工具（给技能脚本用）
## 发射一颗子弹。dir 相对朝向（x>0 向前），params 同 DnfPassiveObject，另有 speed / range / source。
## 向下飞的子弹落地即消失。
func fire_bullet(obj_rel: String, offset: Vector3, dir: Vector3, params := {}) -> DnfPassiveObject:
	var p: Dictionary = params.duplicate()
	var speed := float(p.get("speed", BULLET_SPEED))
	var rng := float(p.get("range", BULLET_RANGE))
	var d := dir.normalized()
	p["vel"] = d * speed
	if not p.has("life_ms"):
		p["life_ms"] = rng / speed * 1000.0
	if not p.has("pierce"):
		p["pierce"] = false
	if d.z < 0.0 and not p.has("on_update"):
		p["on_update"] = _bullet_ground_check
	var b := spawn_object(obj_rel, offset, p)
	if b.info != null and p.has("source"):
		b.info.source = str(p["source"])
	return b


## 左轮枪口火光图片编号（shooteffect/pistol%d%d）：装填银弹时白色 03，否则普通 04。
func muzzle_args() -> String:
	return "03" if int(mods.get("silver_bullets", 0)) > 0 else "04"


func _bullet_ground_check(o, _dt: float) -> void:
	if o.pos.z < -6.0:
		o.kill()


func nearest_enemy():
	var best = null
	if world == null:
		return null
	for t in world.enemies_of(self):
		if best == null or pos.distance_to(t.pos) < pos.distance_to(best.pos):
			best = t
	return best


## 银弹：装填中的子弹命中时追加光属性魔法伤害。
func _load_silver(b: DnfPassiveObject) -> void:
	var n := int(mods.get("silver_bullets", 0))
	if n <= 0 or b == null:
		return
	mods["silver_bullets"] = n - 1
	var pct := float(mods.get("silver_pct", 0.0))
	b.on_hit_cb = func(_o, target, _dmg):
		var extra := DnfAttackInfo.from_dict({"attack_type": "magic", "element": "light", "reaction": "none"})
		extra.power(pct)
		extra.source = "silverbullet"
		extra.hitstop_ms = 0.0
		if world:
			world.apply_hit(self, target, extra)


## ms 毫秒后调用 cb（key 非空时，同 key 的旧计时器先立即执行并移除）。（内核 DnfStatus）
func add_timer(ms: float, cb: Callable, key := "") -> void:
	status.add_timer(ms, cb, key)


## 限时 buff：把 values 写进 mods，ms 后还原（重复施放刷新）。（内核 DnfStatus.add_buff）
func set_buff(key: String, values: Dictionary, ms: float) -> void:
	status.add_buff("buff_" + key, ms, values)
