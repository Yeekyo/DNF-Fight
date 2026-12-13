extends DnfCharacter
## 散打（女格斗家 growtype 2，觉醒：武神）职业脚本。
## 与内核默认实现的差异：
##   1) 属性加成：stat() 叠加 mods["stat_add"]（钢筋铁骨、霸体护甲的物防等）。
##      公平决斗场属性字典是 DnfData 缓存的共享对象，不能直接改，所以在这里叠加。
##   2) 学了「疾风追击」时，前冲攻击命中不再击倒（skl 说明：“前冲攻击命中敌人时，敌人不会倒地”）。
##   3) 给技能用的减益/计时器封装（武神强踢降攻速、霸体护甲到期还原）：add_rate_debuff()、add_timer()，实际由内核 DnfStatus 计时。
## 普攻 4 段（attack1..4，attack4 是踢腿）、跑攻（dashattack，肩撞，浮空倒地）、跳攻（jumpattack，下踢）
## 全部用 chr 的 motion/attack info 数据，由内核默认流程驱动，没有职业特殊处理。

func stat(name: String, default := 0.0) -> float:
	var add: Dictionary = mods.get("stat_add", {})
	return super.stat(name, default) + float(add.get(name, 0.0))


## 属性加成（可为负）。被动与 buff 共用。
func add_stat(name: String, v: float) -> void:
	var add: Dictionary = mods.get("stat_add", {})
	add[name] = float(add.get(name, 0.0)) + v
	mods["stat_add"] = add


func start_dash_attack() -> void:
	super.start_dash_attack()
	if has_skill("dashafterdash") and cur_atk != null:
		# 估：只取消击倒/挑起，保留推力
		cur_atk.reaction = "damage"
		cur_atk.direction = "horizon"
		cur_atk.lift_up = 0.0


## 给目标加一个速率减益（mult < 1），ms 后自动恢复。同类减益刷新时间不叠加。（内核 DnfStatus）
func add_rate_debuff(target, kind: String, mult: float, ms: float) -> void:
	target.status.add_buff("debuff_" + kind, ms, {kind: mult}, true)


## ms 毫秒后调用 cb（key 非空时同 key 的旧计时器先立即执行并移除，用于 buff 刷新）。（内核 DnfStatus）
func add_timer(ms: float, cb: Callable, key := "") -> void:
	status.add_timer(ms, cb, key)
