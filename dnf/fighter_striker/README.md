# 散打（女格斗家 growtype 2，觉醒：武神）

数据：`data/`（`python3 -I tools/build_reference.py fighter_striker` 生成），技能数据表见 `SKILLS.md`。
没有用到 `data_extra.txt`：散打决斗场技能用到的 ani/atk/obj 生成器都已匹配到；skl 没写动作的技能（分身、霸体护甲、
念气波、抛沙、闪电之舞）改用 chr 里已有的通用 motion（buff / throw / shoot）或其它技能动作，见下表。

## 职业概述

- 属性：`character.json.fair_pvp_stats`（`etc/fairpvpstat.etc` 的格斗家 grow 2 行：HP 47385、物攻 4145、物防 4045、
  硬直 7815、体重 500000、跳跃力 4700……）。被动的物防加成（钢筋铁骨、霸体护甲）通过职业脚本叠加。
- 普攻：chr `[attack motion]` 4 段 `attack1..4`（刺拳、连拳、回旋踢、上踢），`[attack info]` 对应 `attackinfo/attack1..4`，
  内核默认流程（X 连按）。
- 跑攻：`dashattack`（肩撞，atk 击倒 + 浮空 300、damage bonus +20）。**学了疾风追击时**跑攻命中不再击倒
  （skl 说明“前冲攻击命中敌人时，敌人不会倒地”），由 `fighter_striker.gd` 的 `start_dash_attack()` 改写攻击信息。
- 跳攻：`jumpattack`（下踢），内核默认。
- 职业脚本 `fighter_striker.gd`：
  - `stat()` 叠加 `mods["stat_add"]`；`add_stat(name, v)`（公平决斗场属性字典是 DnfData 缓存的共享对象，不能直接改）。
  - `add_rate_debuff(target, "move_rate"/"attack_rate", mult, ms)`：碎骨缓速、武神强踢降攻速。
  - `add_timer(ms, cb, key)`：与状态无关的计时器（buff 到期还原，同 key 刷新）。
- `striker_util.gd`（无 class_name，preload 使用）：投技的攻击框×受击框手动判定、找最近敌人、生成独立攻击信息。

## 技能表

数值列含义、ani/atk/obj 细节都写在各技能脚本文件头。威力一律用 `prop(i)`（决斗场 `[pvp] [level info]` 当前等级行）。

| ID | key | 名称 | 指令 | 实现要点 | 数据来源 | 估值项 |
|---|---|---|---|---|---|---|
| 1 | shouldercharge | 铁山靠 | →→Z | 前冲肩撞，霸体；初速 sd(2)=800、减速 sd(3)=-2500 | shouldercharge.[pvp].ani（dt=1）、atk 击倒 | static data 的含义 |
| 2 | crouch | 蹲伏 | ↓↓C | 保持单帧 crouch（受击框高 5px，躲上段）；按住↓最多 prop(0)=2s；蹲伏中按 X/Z 打出 prop(1)=200% 上勾拳反击 | crouch.ani | 反击用 liftupper 动作/atk、最短蹲 300ms、浮空力 200 |
| 4 | crashlowkick | 碎骨 | →↓Z | 下段踢 ×1.28 速，418%；命中按几率缓速（移速 -19.3%、攻速 -5.8%，5s） | crashlowkick.ani/atk | 缓速用 mods 实现（内核无异常状态） |
| 5 | liftupper | 上勾拳 | Z | 起手霸体（ani dt=1），158%+40，浮空力比率 147% | liftupper.ani/atk | 基础浮空力 200 |
| 6 | damagelowkick | 下段踢 | ↓&Z | 253%+32，可打倒地，长硬直 | damagelowkick.ani/atk | 硬直 = sd(0)=500ms |
| 7 | ironskin | 钢筋铁骨（被动） | - | 物防 +1467（pvp 专用等级数值，生效） | skl [pvp] | 体力不换算 |
| 8 | kensin | 分身 | →Space | 播放 buff 动作，记录持续 5s（mods.kensin） | buff motion | **挡弹分身未还原** |
| 9 | suplex | 背摔 | →&Z | trysuplex 攻击框手动判定抓取 → grab → suplex 动作举过头摔到身后 → release_target 结算 178%+178（击倒、无视霸体）+ 落点 suplexsub 冲击波（固定 192，不再打被摔者） | trysuplex.[pvp]/suplex.ani、suplex atk、po/suplexsub | 每帧举起位置、摔地弹起力 |
| 12 | energyball | 念气波 | ↓→Z | shoot 动作第 3 帧（≈施放时间 250ms）发射 po/energyball，魔法光属性 68%+3，射程 prop(1)=240px，命中消失 | po/energyball | 飞行速度 480px/s、感电未实现 |
| 13 | throwsand | 抛沙 | ←→Z | throw2 动作第 2 帧生成 po/throwsand（原地扇形），116%+8 | po/throwsand | 失明未实现 |
| 17 | stomp | 鹰踏 | (空中)Z | 空中蓄势 100ms 后以 sd(0)=-850 俯冲，踩中弹起再踩，第 prop(2)=3 下改用 stompfinish（[SET FLAG]1 空中停顿、2 俯冲，235%+13），落地结束 | stomp/stompfinish.ani/atk | 弹起速度 420、俯冲前进 120 |
| 19 | closepunch | 寸拳 | ←↓→Z | 贴身一拳 644%（×1.17 速），命中定身 500ms；出拳帧生成 po/closepunchsub 冲击波 424% | closepunch.ani/atk、po/closepunchsub | 定身 = atk hit_info[2]=500 的推测含义；冲击波不论是否命中都出 |
| 20 | superarmor | 霸体护甲 | ↑↑Space | buff 动作结束后：霸体 6.843s、物防 +1814、移速 -5%；到期还原，重复施放刷新 | skl [pvp] | 移速取决斗场列 lv(3)=-5（static data 是 -10） |
| 34 | equipboxingglove | 拳套掌握（被动） | - | 无效果（装备许可） | - | - |
| 46 | singlekick | 前踢 | ↑&Z | 158%+45，击飞力比率 124% | singlekick.ani/atk | 击飞：push = sd(0)/2×比率，lift = 100×比率 |
| 56 | armormasterylightsk | 武斗轻甲专精（被动） | - | 不生效（公平决斗场不计装备） | - | - |
| 58 | whirlwindkick | 旋风腿 | ←↓→C | whirlwindkick.[pvp] 动作播放 prop(1)=4 遍，每遍一次判定 78%，边转边前进 | whirlwindkick.[pvp].ani/atk | 前进速度 sd(0)=250 |
| 68 | lightningdance | 闪电之舞 | ←→→Z | 起手踢（singlekick 动作）后，在 sd(0)=350×sd(1)=120 范围内找敌人，两侧交替瞬移攻击，最多 prop(0)=10 次，每次 55%；目标无敌/过高/离开范围即停 | lightningdance atk | **无专用动作**（借 singlekick/attack4 ×1.6 速）、瞬移无敌 150ms、落点距离、高度上限 150 |
| 71 | strongestlowkick | 武神强踢（觉醒） | ↑↑↓↓Z | 全程霸体：stamp 震地使前方 480px 内敌人僵直（1 点伤害）并在 200px 内降攻速 50% → ready 吸到身前 → 下段踢 522% + 地震 po/strongestlowkicksub | strongestlowkick*.ani、atk、po | 僵直 2s、吸附速度、地震威力取 lv(2)=60% |
| 72 | nenshield | 乱舞·千叶花（被动） | - | 不生效：只有念帝（气功师觉醒）能学 | skl growtype | - |
| 80 | dashpunch | 崩拳 | ↑→Z | 304%，×1.44 速；出拳中可按方向键移动；硬直 = sd(0)=750ms × 163.1% | dashpunch.ani/atk | 硬直换算、移动速度 260/120 |
| 84 | dashafterdash | 疾风追击 | (跑攻中)X | 跑攻第 1 帧后按 X 触发；每段中再按 X 接下一段（每段扣 MP），共 4 段 60/88/73/119% | dashafterdashcombo1..4 | 第 1~3 击改为站立硬直（见下） |
| 86 | earthbreak | 金刚碎 | →↑Z | 向前小跳 → 第 3 帧砸地：po/earthbreakin 198% + po/earthbreakout 冲击波（固定 198，浮空力比率 164%）；收招僵直 0.385s | earthbreak.ani、po/earthbreakin/out(.[pvp]) | 小跳距离 50px、冲击波基础浮空力 150；范围增加比率未用 |
| 169/174/175/190/195 | 通用 | 后跳/基础精通/跃翔/受身蹲伏/生命之源 | - | common/skills | - | - |

### 冒烟测试说明

- buff 类 hits=0：分身（kensin）、霸体护甲（superarmor），以及通用的后跳/跃翔/受身蹲伏。
- `smoke_prepare`：蹲伏（预按 X，测反击派生）、鹰踏（先放到空中 150px）、疾风追击（预按 X，测第 2 段派生）。
- 指令优先级：蹲伏 120、旋风腿 110（都要高于后跳 ↓&C 的 100），鹰踏 60（空中 Z），疾风追击 150（跑攻中 X）。

## 未还原 / 简化

- **异常状态**：碎骨减速、念气波感电、抛沙失明已接内核 DnfStatus（失明的命中率降低暂未参与判定）。
- **分身**：2 个半透明分身（HP = sd(0)，挡一次攻击、挡投射物），数量与位置为估值。
- **闪电之舞**：原版是程序控制的残影瞬移，没有 ani；这里借用现有踢腿动作，节奏是估值。
- **atk 的 `direction = lift_up` 但 `reaction = damage`**（疾风追击 1~3 击、闪电之舞）：原版是“站立受击（上挑受击动作）”，
  内核 `launches_ground_target()` 会把它当成挑空。疾风追击在脚本里改成 horizon 以保证连段；闪电之舞保留（会轻微挑起）。
- 很多 `[static data]` 列含义不明，凡使用的都在脚本头注释标了“估”。
- 公平决斗场里的“体力/力量”等基础属性加成（钢筋铁骨、霸体护甲的体力）不换算。
- 范围增加比率（金刚碎）、大小比率（念气波）还没有调用内核 scale_boxes（prop 为 100% 时无影响）。
- dashpunchex / blockbuster / suplexcyclone 等文件属于男格斗家或后期版本，未使用。
