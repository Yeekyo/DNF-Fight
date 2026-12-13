extends DnfCharacter
## 驱魔师（圣职者 growtype 3，武器：图腾，觉醒：神之代理人 / 觉醒：苍龙击）职业脚本。
## 普攻 / 跑攻 / 跳攻用内核默认实现（chr 的 attack motion / attack info）。
## 主动技能都有专用脚本（skills/*.gd，共用 exorcist_skill.gd）；后跳 / 跃翔 / 受身蹲伏走 common。
## 式神白虎在技能结束后仍跟随：这里每帧推进白虎的放雷（决斗场数据下实际不放雷，见 baekho.gd）。


func _update_state(dt: float) -> void:
	super._update_state(dt)
	var b = skill("baekho")
	if b != null and b.has_method("tick_tigers"):
		b.tick_tigers(dt)
