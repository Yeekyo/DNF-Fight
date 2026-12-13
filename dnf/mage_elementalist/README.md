# 元素师（女魔法师 growtype 1，觉醒：大魔导师）

来源：`character/mage/mage.chr`、`skill/mage/*.skl`（决斗场 `[pvp]` 段）、`passiveobject/character/mage/*.obj`。
数据表见 `SKILLS.md`，生成器漏掉的文件列在 `data_extra.txt`（杰克爆弹/爆炸、稻草人、人偶生成器、属性轰炸爆炸 atk 等）。

## 文件

| 文件 | 说明 |
|---|---|
| `mage_elementalist.gd` | 职业脚本（跑攻保持帧、魔法护盾/移动施法的受伤结算） |
| `mage_skill.gd` | 元素师技能基类（无 class_name）：读条 → 蓄气 → 释放流程、buff 流程、命中后限定取消、冷却缩减、计时器对象、攻击框缩放等工具 |
| `skills/<skl名>.gd` | 每个技能一个脚本，文件头注释写了 ID/指令/数值列含义/使用的 ani、atk、obj/估值项 |

## 职业概述

- **属性**：公平决斗场属性 `etc/fairpvpstat.etc`（job 3 / grow 1）：魔攻 4145、物攻 2905、HP 32146、MP 36250、
  hit recovery 5690、jump power 3500、weight 400000。技能以魔法攻击为主，龙牙/天击/落花掌与普攻为物理。
- **普攻**：`attack1~3`（魔杖挥击 3 段，物理；atk damage_bonus -25/-5/+40；第 2 段 lift_up 挑起、第 3 段击倒），
  直接用公共内核的连段逻辑。魔法星弹是独立主动技能（无指令，快捷栏释放），普攻不发射魔法弹。
- **跳攻**：`jumpattack`（魔杖下劈，3 帧攻击框，击倒），公共逻辑。
- **跑攻**：`dashattack.ani` 第 3 帧 delay=10000 是程序控制的保持帧（持杖前冲滑行）。公共内核把它当普通帧播放，
  导致跑攻 10 秒才结束。职业脚本覆写 `_on_frame/_update_state`：进入攻击帧给前冲速度 420px/s（估），
  在保持帧里速度被地面摩擦衰减到 60px/s 以下或保持超过 350ms（估）后跳到收招帧。

## 施法流程（mage_skill.gd）

- **读条**：chr `[throw motion]` X-1（throw_1 单手 / throw_2 双手 / throw_3 大施法 / throw_4 眨眼），
  时长 = skl `[casting time]` / 施放速度（`rate("cast")`，魔法记忆 +25%、魔法秀 +46.8%）。读条中被打（非霸体）即打断。
- **蓄气**：读条结束时仍按住 Z 继续蓄气，松开或到上限释放；上限 = skl 说明里的“蓄气时间上限”（level property 中类型 ≥0 的项指向
  `[static data]`，用 `sd()` 读取）× `mods.charge_rate`。数值在“未蓄气 ~ 满蓄气”之间线性插值（`by_charge`）。
  学了移动施法时蓄气中可以 80% 速度移动，期间受伤 +25%。快捷栏释放没有“按住”概念，等于不蓄气。
- **释放**：X-2 动作，在 `release_frame` 帧生成投射物，动作结束技能结束。投射物在技能结束后继续存在。

## 技能表

| ID | key | 名称 | 指令 | 实现要点 | 数据来源 | 估值项 |
|---|---|---|---|---|---|---|
| 2 | magicaltempoup | 魔法秀 | ↑→+Space | buff 动作；20s 内冷却 -23.4%、施放速度 +46.8%、蓄气上限 -46.8%（限时 mods） | level property | 说明文字与数值不符，按数值实现 |
| 3 | warpondamage | 替身草人 | (受击/浮空/倒地时)Z | 原地留稻草人，向后瞬移，短暂无敌，0.78s 僵直后恢复；priority 200 | prop(0)、po/decoy | 瞬移距离 sd(1)=300、无敌 300ms、稻草人 1s |
| 4 | thrust | 龙牙 | →(按住)+Z | thrust.ani/atk；命中后可取消进入天击/落花掌（cancel_into） | prop(0..2) | 前滑速度 |
| 11 | magicmissile | 魔法星弹 | 无（快捷栏） | 读条 420ms，单手抛出星弹，↑↓ 调方向，70% 穿刺 | prop(0..2)、sd(4)、po/magicmissile | 速度 550、调向速度 |
| 12 | upperswing | 天击 | Z | upperswing.ani；浮空力 = 基数×142.9%；按 ↑↓ 侧滑后回来攻击 | prop(0..3) | 浮空力基数 230、侧滑速度 |
| 14 | handstrike | 落花掌 | →→+Z | handstrike.[pvp].ani 第 7 帧蓄气保持；满蓄气换 strengthhandstrike | prop(0..5)、sd(2) | 推力/浮空力基数；间接伤害未实现 |
| 15 | launchjol | 杰克爆弹 | ↓→+Z | 蓄气型；爆弹碰到敌人或飞完射程 → launchjolfireexplosion 爆炸（承担伤害）；跳跃中可放（空中施放被动） | prop(0..9)、sd(1) | 速度 480、发射高度；空中 sd 含义 |
| 16 | launchfrosthead | 冰霜雪人 | ↓+Z | 蓄气型；雪人跳跃追踪最近敌人，命中消失 | prop(0..8)、sd(5) | 速度、转向、跳跃；减速/冰冻未实现 |
| 17 | launchfluorescent | 光电鳗 | ↓↑+Z | 蓄气型；3 条电鳗绕施放者旋转并扩散，多段 | prop(0..7)、sd(1..2) | 角速度、扩散速度、多段间隔 300ms |
| 18 | launchblackcat | 暗影夜猫 | ←→+Z | 蓄气型；Shoot→MoveGo→Turn→MoveReturn→Return，去回各命中一次 | prop(0..9)、sd(1) | 速度基数 260 |
| 25 | summonhodor | 契约召唤：赫德尔 | ↑+Z | 简化：不可见召唤物 20s，只实现“投掷石头” | prop(1)、prop(6)、prop(14..15) | 位置、射程、石头速度/反应；本体与其余招式未实现 |
| 26 | void | 虚无之球 | →↓→+Z | 蓄气型；黑球缓慢前进（Void1 保持帧），每 0.5s 一段 | prop(0..5)、sd(2) | 速度 200 |
| 27 | halloweenbuster | 杰克降临 | ↑→→+Z | 蓄气型；巨型爆弹从空中斜落到前方，落地生成冲击波 halloweenbustersub | prop(0..7)、sd(0..2) | 落点 sd(1)、速度 sd(0) 的含义、起点高度 |
| 28 | disenchant | 驱散魔法 | ↓↓+Space | 480px 内敌人攻速/移速/施放 -10%（1s）；自身力智 +30（20s，折算攻击%） | prop(0..8) | 力智→攻击% 换算；驱散 buff 未实现 |
| 29 | elementalchain | 元素点燃 | ↑↓+Space | 60s 内使用火/冰/光/暗技能点亮徽章（13s），按徽章数加智力（折算魔攻%） | prop(0..5) | 智力→魔攻% 换算 |
| 31 | sunburst | 雷旋 | ←↓→+Z | 蓄气型；以施放者为中心的旋转雷球（大攻击框），单段 | prop(0..3)、sd(0) | 高度 |
| 37 | aurashield | 魔法护盾 | ↓↑+Space | 开关式；18% 伤害改扣 MP（1HP=1.15MP），MP 不足失效（职业脚本 take_hit） | prop(0..1) | 开关式、MP 不足处理 |
| 43 | provocationdoll | 挑衅人偶：舒露露 | →+Space | 抛出人偶对象 10s，395px 内敌人魔防 -1118 | prop(1..3)、po/provocationdollcreater | 落点 sd(0)/2；嘲讽/可受击未实现 |
| 55 | thunderstrike | 天雷 | ↑↓↑+Z | 蓄气型；游标（方向键移动，2s）+ X 落雷 3 次（满蓄气 4 次并眩晕） | prop(0..5)、sd(4)、sd(8) | 蓄气上限 sd(2)、游标初始位置/速度、超时自动落下剩余闪电、眩晕用强制硬直近似 |
| 56 | wallofice | 冰墙 | ↓↓+Z | 四面冰墙升起（*1 带攻击框）→ 保持 5.24s（*2 保持帧）→ 碎裂 | prop(0..1)、po/wallofice + walloficemgr atk | 墙的距离；阻挡/墙 HP/减速未实现 |
| 57 | flamestrike | 烈焰冲击 | ↑↑+Z | ground + blast 两层同时生成；范围 ×115%、浮空力 ×141% | prop(0..2)、sd(1..3) | 落点（sd 含义）、↑↓ 纵深偏移 |
| 74 | elementalshower | 属性轰炸（觉醒） | ↑↑↓↓+Z | 读条 1.5s 后引导 2.5s：魔法阵可移动，每 0.25s 四属性结晶各落 1 颗（共 40）→ 最终 5 颗；结晶落地停留后爆炸（二次伤害） | prop(0..8)、sd(1/5..10) | 引导时长 sd(1)、魔法阵范围、下落高度/速度、全程霸体 |
| 19 | castspeedup | 魔法记忆（被动） | — | mods.cast_rate ×1.25、charge_rate ×0.8 | prop(0..1) | — |
| 38 | moveoncast | 移动施法（被动） | — | 蓄气中可 80% 速度移动，移动中受伤 +25% | prop(0..1) | 前冲按走路处理 |
| 42 | launchjolonjump | 空中施放：杰克爆弹（被动） | — | 标记被动；杰克爆弹加入 JUMP 可用状态，-35° 斜下飞行、后坐力 | sd(0..3) | sd 各项含义 |
| 107 | armormasteryclothem | 元素师布甲专精（被动） | — | 不生效：公平决斗场无装备 | — | — |

通用技能（后跳、跃翔、受身蹲伏、基础精通、生命之源）用 `common/skills/`。

### smoke 里 hits=0 的技能（正常）

魔法秀、替身草人、驱散魔法、元素点燃、魔法护盾、挑衅人偶（buff/辅助类，不造成伤害）；
契约召唤：赫德尔（召唤类，石头在技能结束后才扔出）；后跳/跃翔/受身蹲伏（通用）。

## 未还原 / 简化

- **异常状态**：冰霜雪人减速 / 冰冻、冰墙减速、天雷眩晕已接内核 DnfStatus。
- **大小比率**：内核 scale_boxes，判定框和画面一起缩放。
- **可受击物件**：冰墙（HP、挡弹、挡人）、舒露露（可被打）已实现；赫德尔本体未实现。
- **驱散 buff**：没有统一的 buff 表，无法区分 buff 与被动修正。
- **力量/智力**：按 10 点 ≈ 攻击 +1% 估算（`mage_skill.int_to_matk_pct`）。
- **魔法秀的技能 id 列表**（static data）未细分，对所有元素师脚本技能生效。
- 落花掌“被打飞的敌人撞到其他敌人”的间接伤害（handstrikehitwall/floor）未实现（单挑无意义）。
- 投射物速度、发射高度、游标/魔法阵位置等程序数值全部为估值（见各脚本 `const`）。
