extends DnfSkill
## 40 暴走  指令：→→ + Space    决斗场 Lv16  CD 40s  MP 192
## 数值：prop(0) = lv(0)×0.001 持续 20 秒   prop(1) = lv(1) 增加力量 253   prop(2) = lv(5)×0.1 移动速度 +12%
##       prop(3) = lv(6)×0.1 攻击速度 +12%   prop(4) = lv(7) 异常状态抗性 +24   prop(5) = lv(4) 减少智力 75
##       prop(6) = lv(2) 减少物防 50%   prop(7) = lv(3) 减少魔防 33%（说明文字 <float1>%%，缩放 1.0 → 原值即百分比）
##       prop(8) = lv(12) 被攻击时增加力量 10   prop(9) = lv(13)×0.001 被攻击加力量持续 7.5 秒   最多重叠 sd(0)=5 次
## 原版说明：进入暴走状态增加力量、移速、攻速和异常抗性，自身智力、物防、魔防减少；被攻击时追加力量，最多 5 层。
## 实现：施放动作 summon2（第 9 帧生效）；add_buff 加力量 "str"、减智力 "int"（点数，内核 DnfCharacter.atk_pct 按
##       DnfConst.stat_pct 换算为物攻 / 魔攻 %：v / (250 + BASE_STAT 1000)，估；力量 +253 ≈ 物攻 +20.2%，智力 −75 ≈ 魔攻 −6%）、
##       异常状态抗性 "status_resist" +prop(4)（DnfStatus.apply 按 抗性 × 0.1% 抵抗：24 → 被施加几率 ×0.976，估）/ 移速 / 攻速；
##       物防 / 魔防按百分比降低（复制 stats 后修改，结束时还原）；pre_hit 钩子：受击时力量层数 +1（上限 sd(0)），持续 prop(9) 秒后清零。
## 缺素材：原版暴走光效 character/swordman/effect/rage/*（cast / dust / attack01~03）不在本客户端任何包里（裁剪前的全量索引也没有，
##         应为后期版本素材），暂不显示光效。

## 注意：DnfStatus.add_timer 用同一个 key 重新登记时会先立刻执行旧回调，所以总是先登记定时器、再施加效果。
var on := false
var _stacks := 0
var _def := Vector2.ZERO
var _stack_until := 0.0


func setup() -> void:
	pre_hit_always = true


func on_start() -> void:
	owner.vel = Vector3.ZERO
	vars["done"] = false
	play("summon2", "cast")


func on_frame(i: int, f: Dictionary) -> void:
	if (f.get("flag", -1) == 65534 or i == 9) and not vars.get("done", false):
		vars["done"] = true
		_begin()


func _begin() -> void:
	if on:
		_end()
	var ms := prop(0, 20.0) * 1000.0
	var me = self
	owner.status.add_timer(ms, func(): me._end(), "reckless_end")
	on = true
	owner.status.add_buff("reckless", ms, {"str": prop(1, 253.0), "int": -prop(5, 75.0), "status_resist": prop(4, 24.0),
		"move_rate": 1.0 + prop(2, 12.0) / 100.0, "attack_rate": 1.0 + prop(3, 12.0) / 100.0})
	owner.stats = owner.stats.duplicate()
	_def = Vector2(float(owner.stats.get("physical defense", 0.0)) * prop(6, 50.0) / 100.0,
		float(owner.stats.get("magical defense", 0.0)) * prop(7, 33.0) / 100.0)
	owner.stats["physical defense"] = float(owner.stats.get("physical defense", 0.0)) - _def.x
	owner.stats["magical defense"] = float(owner.stats.get("magical defense", 0.0)) - _def.y


func _end() -> void:
	if not on:
		return
	on = false
	owner.stats["physical defense"] = float(owner.stats.get("physical defense", 0.0)) + _def.x
	owner.stats["magical defense"] = float(owner.stats.get("magical defense", 0.0)) + _def.y
	_def = Vector2.ZERO
	owner.status.remove_buff("reckless")
	owner.status.remove_buff("_reckless_stack")
	_stacks = 0


func on_owner_pre_hit(hit: Dictionary) -> void:
	if not on or hit["blocked"]:
		return
	var now: float = owner.now_ms()
	if now > _stack_until:
		_stacks = 0
	_stacks = mini(_stacks + 1, int(sd(0, 5.0)))
	_stack_until = now + prop(9, 7.5) * 1000.0
	# 叠层 buff 用下划线 key（HUD 不单列），层数显示在暴走那一格的角标上；7.5 秒没再受击时角标归零
	var keep := prop(9, 7.5) * 1000.0
	owner.status.add_buff("_reckless_stack", keep, {"str": prop(8, 10.0) * _stacks})
	owner.status.set_buff_stacks("reckless", _stacks)
	owner.status.add_timer(keep + 1.0, func():
		if on and owner.now_ms() > _stack_until:
			owner.status.set_buff_stacks("reckless", 0))


func on_ani_end() -> void:
	finish()
