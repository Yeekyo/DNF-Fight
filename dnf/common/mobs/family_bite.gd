extends DnfMobBehavior
## 族脚本 · 咬住（丛林僵尸 55003、盗尸者骨狱息 55011、燃烧者赫拉 50501）：
## 第 1 招 TryBite 扑上去 → 碰到就抓住，循环 etc 0（Bite）咬 rand([int data] 0, 1) 口 → etc 1（ReleaseBite）放开。
## 用 DnfSummon 的 hold 模块实现（unit = loop：每循环一次咬一口）。每口伤害 / 放开伤害为估值。

const BITE_IDX := 1
const TICK_PCT := 60.0      # 估：每口 = 该招攻击力 60%
const FINAL_PCT := 40.0     # 估：放开时的一下


func setup(s: DnfSummon) -> void:
	var lo := int(int_data(s, 0, 2.0))
	var hi := maxi(lo, int(int_data(s, 1, float(lo))))
	var h: Array = s.modules.get("hold", []).duplicate()
	h.append({"attack_index": [BITE_IDX], "offset": [28, 0], "animation_index": [0], "min_hold": [lo], "max_hold": [hi],
		"unit": ["loop"], "release_anim": [1], "tick_pct": [TICK_PCT], "final_pct": [FINAL_PCT]})
	s.modules["hold"] = h
