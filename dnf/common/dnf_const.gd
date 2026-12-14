class_name DnfConst
## 物理与时序常量。
## DNF 原版这些数值硬编码在客户端 exe 里，Script.pvf 中没有，这里全部是估值（标注“估”），
## 以后按录像（my resource/videos）逐项校准。PVF 中能读到的数值（技能百分比、浮空力、推力、
## 帧延迟、判定框……）一律从 data/*.json 读取，不在这里写死。
## 可调项是 static var：对局开始时用 DNF-Fight/data/config/physics.json 覆盖（apply()），练习场 F7 热重载。

const TICK_MS := 1000.0 / 60.0

# ---- 世界（像素；x 横向，y 纵深（向下为正），z 高度（向上为正）） ----
static var GRAVITY := 1800.0              # 估：px/s²
static var STAGE_RECT := Rect2(0, 0, 1200, 180)  # 估：决斗场可走区域 x∈[0,1200] y∈[0,180]

# ---- 移动 ----
static var WALK_X := 210.0                # 估：move speed = 1000(‰) 时的横向走速 px/s
static var WALK_Y := 150.0                # 估：纵深走速
static var DASH_MULT := 2.1               # 估：跑动倍率
static var DOUBLE_TAP_MS := 250.0         # 估：双击方向键进入跑动的间隔
static var JUMP_VZ_PER_POWER := 1.42      # 估：chr [jump power](430) × 系数 → 起跳速度 px/s
static var JUMP_X_PER_SPEED := 1.6        # 估：chr [jump speed](95) × 系数 → 跳跃横移速度 px/s
static var JUMP_DASH_X_MULT := 1.8        # 估：跑跳横移倍率

# ---- 受击 ----
static var LIFT_SCALE := 2.0              # 估：atk [lift up] → 竖直初速 px/s
static var PUSH_SCALE := 1.6              # 估：atk [push aside] → 水平初速 px/s
static var GROUND_FRICTION := 1500.0      # 估：地面受击滑行减速 px/s²
static var STD_WEIGHT := 600000.0         # 估：fair pvp [weight] 基准，体重越轻浮空越高
static var HITSTUN_BASE_MS := 280.0       # 估：[hit recovery]=1000(‰) 时的站立硬直
static var HITSTOP_MS := 60.0             # 估：命中停顿（双方）；用武器 / 攻击 [hit info] 数值的攻击按其值（WEAPON_HITSTOP_SCALE 倍）
static var WEAPON_HITSTOP_SCALE := 1.0    # 估：chr [weapon hit info] 第 3 项（50~120）按毫秒的打击停顿处理
static var AIR_GRAVITY_GROWTH := 0.12     # 估：每次空中受击重力 +12%（浮空保护）
static var BOUNCE_MIN_VZ := 260.0         # 估：落地速度超过此值弹起一次
static var BOUNCE_KEEP := 0.35            # 估：弹起保留速度比例
static var DOWN_MS := 650.0               # 估：倒地躺地时间
static var DOWN_HIT_LIMIT := 2            # 估：倒地后最多再被追击次数
static var GETUP_INVINCIBLE_MS := 500.0   # 估：起身无敌
static var GETUP_FALLBACK_MS := 600.0    # 估：没有可用起身动画（无效 / 循环）时多久直接站起
static var GRAB_ESCAPE_MS := 3000.0       # 估：被抓取上限时间（防死锁）

# ---- 指令 ----
static var CMD_STEP_MS := 260.0           # 估：指令相邻两键最大间隔
static var CMD_TOTAL_MS := 700.0          # 估：整条指令最大时长
static var INPUT_BUFFER_MS := 120.0       # 估：按键预输入
static var ATTACK_CHAIN_RATIO := 0.55     # 估：普攻进行到此比例后可接下一段

# ---- 伤害 ----
const LEVEL := 60
const DEF_K := 200.0                 # 防御减伤 = def / (def + DEF_K × 攻击方等级)（DNF 通用公式）
const USE_STAT_SPEED := false       # fair pvp 的攻速/移速/施放速度换算方式未确认，先按 1.0 播放
static var CRIT_RATE := 3.0               # 估：公平决斗场基础暴击率 %
static var BACK_CRIT_BONUS := 10.0        # 估：背击（攻击来自身后）暴击率加成 %
static var CRIT_MULT := 1.5               # 估：暴击伤害倍率
static var COUNTER_DMG_MULT := 1.25       # 估：破招（对手出招中被击中）伤害倍率
static var COUNTER_STUN_MULT := 1.5       # 估：破招硬直倍率
static var DAMAGE_SCALE := 1.0            # 全局伤害倍率（手感调节用；60 版公平决斗场伤害无录像可校准）
## 固定伤害随攻击力放大：固定部分 = 固定值 × 攻击力 / FIXED_ATK_DIV（估）。
## 原版固伤 ∝ 技能固定值 × 独立攻击力 × (1 + 力量或智力 / 250)，公平决斗场属性表只有最终攻击力（≈ 武器攻击 × (1 + 力量 / 250)），
## 没有力量 / 独立攻击力两项，这里取 250 作为整体除数：60 级攻击力约 3900 时固定值放大约 15.6 倍，与同档 % 技能量级相当。
static var FIXED_ATK_DIV := 250.0
## 持续伤害（中毒 / 灼烧 / 出血每跳、感电每次）在固定伤害通道之上的额外倍率（估，手感调节用，见 dnf_status.gd）。
static var DOT_SCALE := 1.0
## 召唤物（召唤师精灵 / 契约兽、机械师机器人等 DnfSummon）攻击力 = 召唤者攻击力 × 本值 × .mob 攻击力%（估：原版召唤物用自己的成长属性）。
static var SUMMON_ATK_RATIO := 0.25
## 机械师机器人（RX-78 / Ez-8 / Ex-S / 风暴）的同一系数（估）：取 0.5 使机械师 RX-78（Lv 高，428%）单次爆炸与漫游枪手同名技能（234% + 23）相当。
## G 系无人机仍用 SUMMON_ATK_RATIO（常驻自动攻击）。
static var ROBOT_ATK_RATIO := 0.5

## ---- 命中 / 回避（MISS）----（任务 12，判定见 DnfWorld.miss_chance）
## 原版数据（Script.pvf）：
##   - etc/etcparameter.etc [stuck rate]：`[pvp type]` 0.5、`[dungeon type]` 1.0 → 决斗场 MISS 几率减半（按“MISS 几率倍率”理解，估）。
##   - 角色 chr / etc/fairpvpstat.etc 没有命中、回避字段 → 公平决斗场基础命中 = 基础回避 = 0。
##   - 公平决斗场武器（etc/fairpvpequipment.etc 的 pvp_*.equ）：[stuck]（命中修正，% 单位，负 = 更准）与 [stuck resistance]
##     （回避，0.1% 单位：东方棍 30 = 3%）。.atk 的 [stuck]（同 % 单位）：抓取 / 必中类 −1000，崩拳类 −100，怖拉修 −20，
##     雷光千击 −1。技能里的命中 / 回避加成（血之狂暴 24 → 2.4%、暗天波动眼 28 → 2.8%）都是 0.1% 单位、说明文字显示为 %。
## 单位换算（估）：[stuck] 1 = 1%（“命中率 −1%”），[stuck resistance] 10 = 1%。
static var STUCK_RATE := 0.5
## 公平决斗场武器的 [stuck] / [stuck resistance]（原值，键 = character.json weapons 的武器类型）。没写的为 0。
const WEAPON_STUCK := {
	"katana": [1, 0], "club": [-1, 0], "lswd": [-1, 0],                                   # 鬼剑士（短剑 / 光剑 0）
	"gauntlet": [-1, 10], "claw": [-1, 0], "boxglove": [-2, 0], "tonfa": [-3, 30],         # 格斗家（手套 0）
	"musket": [-1, 0], "hcannon": [-1, 0], "bowgun": [-1, 0],                              # 神枪手（左轮 / 自动手枪 0）
	"spear": [-1, 0], "pole": [-2, 0], "rod": [1, 0], "staff": [-1, 0],                    # 魔法师（扫把 0）
	"rosary": [-1, 0], "totem": [-1, 0], "scythe": [1, 0], "axe": [-3, 0],                 # 圣职者（十字架 0）
}

## ---- 力量 / 智力 → 攻击力（任务 15）----
## 原版 etc/etcparameter.etc [damage fomula constant] 首项 250：攻击力 ∝ (1 + 力量或智力 / 250)。公平决斗场属性表只有最终攻击力、
## 没有力量 / 智力，按“基础力量 / 智力 ≈ BASE_STAT”（估，与暴走原写法一致）换算：+v 点 ≈ 攻击力 + v / (250 + BASE_STAT) × 100%。
## 角色 mods 的 "str" / "int"（点数，可为负）在 DnfCharacter.atk_pct 里按此换算后计入物理 / 魔法攻击力。
const STAT_DIV := 250.0
static var BASE_STAT := 1000.0


static func stat_pct(points: float) -> float:
	return points / (STAT_DIV + BASE_STAT) * 100.0


enum DamageType { NORMAL = 0, SUPER_ARMOR = 1, UNBREAKABLE = 2 }  # ani [DAMAGE TYPE]


## 用字典覆盖可调常量（键名 = 常量名；Rect2 不在可调范围）。返回实际生效的键。
static func apply(d: Dictionary) -> Array:
	var done: Array = []
	for k in d:
		if String(k).begins_with("_"):
			continue
		match String(k):
			"GRAVITY": GRAVITY = float(d[k])
			"WALK_X": WALK_X = float(d[k])
			"WALK_Y": WALK_Y = float(d[k])
			"DASH_MULT": DASH_MULT = float(d[k])
			"DOUBLE_TAP_MS": DOUBLE_TAP_MS = float(d[k])
			"JUMP_VZ_PER_POWER": JUMP_VZ_PER_POWER = float(d[k])
			"JUMP_X_PER_SPEED": JUMP_X_PER_SPEED = float(d[k])
			"JUMP_DASH_X_MULT": JUMP_DASH_X_MULT = float(d[k])
			"LIFT_SCALE": LIFT_SCALE = float(d[k])
			"PUSH_SCALE": PUSH_SCALE = float(d[k])
			"GROUND_FRICTION": GROUND_FRICTION = float(d[k])
			"STD_WEIGHT": STD_WEIGHT = float(d[k])
			"HITSTUN_BASE_MS": HITSTUN_BASE_MS = float(d[k])
			"HITSTOP_MS": HITSTOP_MS = float(d[k])
			"WEAPON_HITSTOP_SCALE": WEAPON_HITSTOP_SCALE = float(d[k])
			"AIR_GRAVITY_GROWTH": AIR_GRAVITY_GROWTH = float(d[k])
			"BOUNCE_MIN_VZ": BOUNCE_MIN_VZ = float(d[k])
			"BOUNCE_KEEP": BOUNCE_KEEP = float(d[k])
			"DOWN_MS": DOWN_MS = float(d[k])
			"DOWN_HIT_LIMIT": DOWN_HIT_LIMIT = int(d[k])
			"GETUP_INVINCIBLE_MS": GETUP_INVINCIBLE_MS = float(d[k])
			"GRAB_ESCAPE_MS": GRAB_ESCAPE_MS = float(d[k])
			"CMD_STEP_MS": CMD_STEP_MS = float(d[k])
			"CMD_TOTAL_MS": CMD_TOTAL_MS = float(d[k])
			"INPUT_BUFFER_MS": INPUT_BUFFER_MS = float(d[k])
			"ATTACK_CHAIN_RATIO": ATTACK_CHAIN_RATIO = float(d[k])
			"CRIT_RATE": CRIT_RATE = float(d[k])
			"BACK_CRIT_BONUS": BACK_CRIT_BONUS = float(d[k])
			"CRIT_MULT": CRIT_MULT = float(d[k])
			"COUNTER_DMG_MULT": COUNTER_DMG_MULT = float(d[k])
			"COUNTER_STUN_MULT": COUNTER_STUN_MULT = float(d[k])
			"DAMAGE_SCALE": DAMAGE_SCALE = float(d[k])
			"FIXED_ATK_DIV": FIXED_ATK_DIV = maxf(1.0, float(d[k]))
			"DOT_SCALE": DOT_SCALE = maxf(0.0, float(d[k]))
			"SUMMON_ATK_RATIO": SUMMON_ATK_RATIO = maxf(0.0, float(d[k]))
			"ROBOT_ATK_RATIO": ROBOT_ATK_RATIO = maxf(0.0, float(d[k]))
			"STUCK_RATE": STUCK_RATE = maxf(0.0, float(d[k]))
			"BASE_STAT": BASE_STAT = maxf(0.0, float(d[k]))
			_:
				continue
		done.append(k)
	return done
