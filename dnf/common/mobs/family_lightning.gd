extends DnfMobBehavior
## 族脚本 · 落雷（落雷凯诺 55022、雷鸣之玩具士兵 50504，共用 [int data] 50 50 5 7 11 15）：
## 施法招改为在目标位置连续落雷：[int data] 2（5）道，每道间隔 LIGHTNING_GAP_MS，光属性魔法；
## 原版落雷是程序生成的物件，这里按远程多段结算（单道威力为估值）。

const LIGHTNING_GAP_MS := 220.0
const LIGHTNING_PCT := 35.0
const LIGHTNING_CD_MS := 4000.0   # 估：落雷按远程直接结算、玩家躲不开，雷鸣玩具兵 [attack delay] 只有 500ms，不加冷却会几只连放（21 层探针十几秒倒下）


func lightning(s: DnfSummon, idx: int, range_x: float, weight := 0.0) -> void:
	var f := {"kind": "ranged", "range_x": range_x, "range_y": 120.0, "hits": int(int_data(s, 2, 5.0)),
		"hit_gap_ms": LIGHTNING_GAP_MS, "cd_ms": LIGHTNING_CD_MS, "magic": true, "element": "light", "pct": LIGHTNING_PCT,
		"status": {"kind": "lightning", "pct": 15.0, "ms": 3000.0, "params": {"lv": 50}}}
	if weight > 0.0:
		f["weight"] = weight
	enable(s, idx, f)
