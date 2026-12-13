# 剑魂（鬼剑士 growtype 1，觉醒：剑圣）

武器固定为**太刀（katana）**：chr 外观与 ani 合并的武器图层都是太刀，所以所有“随武器变化”的技能都按太刀分支实现，
光剑/短剑/巨剑/钝器的分支（以及对应精通）不生效。

## 属性与基础动作

- 属性：`data/character.json.fair_pvp_stats`（`etc/fairpvpstat.etc` job 0 / grow 1）：HP 45005、MP 23550、物攻 3851、
  魔攻 3186、物防 3751、魔防 3136、硬直 7295、跳跃力 4300 ……。装备类被动（轻甲/重甲专精、疾影手）不叠加。
- 普攻：内核默认实现。chr `[attack motion]` 三段 attack1/2/3 + atk attack1/2/3（damage bonus −15/0/+20%，第 3 段挑空击倒）。
  第 3 段后继续按 X 接 **里·鬼剑术**（太刀 4 段，见下）。
- 跑攻：dashattack（+40%）；跑攻中按 X 接 **连突刺**。
- 跳攻：jumpattack（+10%，击倒）；跳攻后继续按 X 接 **空中连斩**；跳跃中按 Z 为 **银光落刃**。
- 后跳（通用技能）中按 X 为 **后跳斩**。

## 职业脚本 `swordman_weaponmaster.gd`

| 覆写/新增 | 作用 |
|---|---|
| `take_hit` | ① 记录“被背击”时刻 `last_back_hit_ms`（逆转反击用）；② 当前技能有 `guard_hit()`（格挡）且攻击来自正面时交给技能处理 |
| `_try_skills` | 后跳（`backstep`）中只允许派生后跳斩，其它技能不能取消后跳 |
| `scaled_ani_data / scale_object_boxes` | 按技能“大小比率”缩放投射物攻击框（银光落刃冲击波、地裂·波动剑、觉醒插地剑） |
| `play_hold_frame` | 只取 ani 某一帧做保持姿势（银光落刃下刺、后跳斩/流心跃空中姿势） |

## 技能表

数值列含义见各技能文件头注释（`prop(i)` = [level property] 第 i 个占位符；类型为正数的占位符取 `[static data]`）。

| ID | key | 名称 | 指令 | 实现要点 | 数据来源 | 估值项 |
|---|---|---|---|---|---|---|
| 1 | guard | 格挡 | ↓↓+X（按住 X） | 保持帧姿势；正面攻击吸收物理 80% / 魔法 35%，不硬直，被推开 0.12s | ani guard；Lv5 通用段 | 最短 250ms/最长 3s、推开速度 |
| 5 | hardattack | 鬼斩 | ↑(按住)+Z | 554%+44 暗属性魔攻，击倒 | ani/atk hardattack | — |
| 7 | hitback | 逆转反击 | (被背击时) Z | 站立硬直中且 600ms 内被背击可用，霸体反击 172% | ani/atk hitback | 反击时间窗 |
| 8 | tripleslash | 三段斩 | →(按住)+Z，再按 Z 追加 | 有太刀精通 → 5 连斩（88/88/88/132/176%+固定）；无则 3 连斩（末段 tripleslash3down 击倒）；每段滑步，可转身；结束后计算 CD | ani/atk tripleslash1..5 | 滑步速度 = sd(0)×0.5、接段帧 |
| 9 | momentaryslash | 拔刀斩 | ←↓→+Z | pvp 版 ani 无攻击框 → 出刀帧生成剑气 obj 判定 477%；太刀追加第二刀（momentaryslashex，太刀精通 75%）；全程无敌 | ani momentaryslash(.[pvp]) / momentaryslashex；obj momentaryslashwave / momentaryslashexwave | 无敌时长、第二刀停顿、剑气持续 |
| 11 | dashattackmultihit | 连突刺 | (前冲攻击中) X | 跑攻出攻击框后接出突刺 156%+13 | ani/atk dashattackmultihit | 接续帧、突刺滑行速度 |
| 16 | ashenfork | 银光落刃 | (跳跃中) Z | 斜下急降刺 198%，落地冲击波固定 198、框 ×128% | atk ashenfork；obj ashenforksub(.[pvp]) | 无专用 ani（借 jumpattack 帧）、下刺速度 |
| 17 | jumpattackmulti | 空中连斩 | 跳攻后空中再按 X | 交替两种斩击 180%(+太刀精通 30%)，每刀托空，每跳最多 4 刀 | ani jumpattackmultislash1/2 | 借用 jumpattack atk、次数、托空速度 |
| 20 | normalwave | 地裂·波动剑 | ↓→+Z | 施放 200ms 后挥剑，砸地帧生成地裂剑气 102%+51（魔法，框 ×121%） | ani wave；obj normalwave（data_extra 补入） | 剑气出现帧 |
| 25 | khazan | 刀魂之卡赞 | →+Space | 召唤卡赞 20s，领域内力量/智力 +75 → 换算成物攻/魔攻 % 加成；重放替换旧卡赞 | ani summon2；obj khazan | 基础力量 1000、领域判定、召唤位置 |
| 46 | upperslash | 上挑 | Z | attack3 动作 + upperslash atk 158%+40，浮空力 lv(1)=500，出招霸体 | atk upperslash | 借 attack3 动作、霸体时长、推力 |
| 49 | backstepcutter | 后跳斩 | (后跳中) X | 后退中挥刀 100%，落地结束 | sd(0)=100 | 借 jumpattack 动作/atk、后退速度保留 50% |
| 58 | vaneslash | 裂波斩 | →↑+Z | 上斩带抓取判定；抓住 → 挑起 50% → 砸下 71% → 脚下裂波 4 段 40%+4 → 最后一击 vaneslashfinal 击飞；落空只出上斩 | ani vaneslashtry(.[pvp]) / vaneslash；obj vaneslash；atk vaneslashfinal（data_extra 补入） | 托举位置、裂波间隔、最后一击时刻、收招截断 |
| 64 | gorecross | 十字斩 | ←→+Z | 两刀各 141%（flag 1 切第二刀），flag 2 召唤血之十字 175%+27 | ani gorecross；atk gorecross1/2；obj gorecross | 血之十字位置；出血未实现 |
| 65 | hopsmash | 崩山击 | →↓+Z | 前跃（上升保持帧 1，下落帧 2 霸体），落地砸地 3 段：2×40% + 末段 hopsmashfinal（+40%，击倒） | ani hopsmash；atk hopsmash/hopsmashfinal | 跃起速度、段数取上限 3 |
| 67 | weaponcombo | 里·鬼剑术 | 普攻第 3 段中再按 X | 太刀 4 段 weaponcomboblade1..4，(100+bonus)%×(1+10%) | ani/atk weaponcomboblade1..4 | 威力口径、接续时机 |
| 68 | chargecrash | 破军升龙击 | ←→→+Z | 霸体冲撞 192%（初速 700、减速 1500），命中或冲完即上斩 287% 挑空；结束后计算 CD | ani/atk chargecrashdash / chargecrashupper（.[pvp]） | sd 的速度解释 |
| 86 | hundredsword | 极·鬼剑术(暴风式) | ↑↑↓↓+Z | 抛剑 3s → 12 把剑环形插地（各 59%）→ 剑阵中 5 次突进斩（39%，吸向中心）→ 上斩终结 237%；全程霸体 | ani hundredsword*；obj hundredswordhit；atk hundredswordfinish | 数值是否为 %、插剑环半径/判定缩放、剑阵中心、吸附比例、霸体范围 |
| 105 | flowmind | 流心 | 快捷栏 | 施放 500ms → 架势（flowmindstay 循环，每秒耗 MP 10），架势中 X/C/Z 派生；结束后计算 CD | ani flowmindstart / flowmindstay | 架势保持 1.5s |
| 107 | flowmindone | 流心:刺 | (流心中) X | 起手后高速突刺（650 px/s、减速 1500），刺中停住；太刀 4 段：83% + 3×(83%×70%)；CD = lv(1) 4006ms | ani/atk flowmindone | 速度解释、刺中停住 |
| 108 | flowmindtwo | 流心:跃 | (流心中) C，空中 X | 向前轻跳（可移动纵深），空中 X 下劈 181% + 太刀 2 段（flowmindtwoattack3，70%）；CD 5152ms | ani flowmindtwojump/attack1/landing | 跳跃/下劈速度 |
| 109 | flowmindthree | 流心:升 | (流心中) Z | 原地跃起上挑 171%×2 段（间隔 sd(7)=120ms，浮空 sd(1)=350）；CD 7926ms | ani flowmindthreeready/attack | 跃起速度、浮空力解释 |
| 169/175/190 | backstep / jumppowerup / quickstanding | 后跳/跃翔/受身蹲伏 | — | 使用 `common/skills` 通用实现 | — | — |

被动：

| ID | key | 处理 |
|---|---|---|
| 13 | blademastery 太刀精通 | 物攻 +1.3%、魔攻 +1.2%（写入 `owner.mods`）；空中连斩 +30%、拔刀斩追击 75%、三段斩 5 连斩由对应技能读取 |
| 4/12/14/15 | 光剑/短剑/巨剑/钝器精通 | 非太刀武器，不生效（脚本只有注释） |
| 27 | weaponmasteryup 武器奥义 | 提升精通等级；决斗场等级由 pvpskilltree 固定，不叠加 |
| 33/37 | 光剑掌握 / 疾影手 | 与换武器相关，决斗场不生效 |
| 94/173 | 轻甲专精 / 重甲精通 | 公平决斗场属性已是最终值，不叠加 |
| 174/195 | 基础精通 / 生命之源 | 通用脚本（pvp 数值为 0 / 不叠加） |

## 冒烟测试说明

`godot --headless --path game -s res://tests/dnf/smoke_dnf.gd -- swordman_weaponmaster` → SMOKE OK。

- hits=0 属正常的技能：格挡（防御）、刀魂之卡赞（召唤/buff）、流心（架势本身）、后跳、跃翔、受身蹲伏。
- `smoke_prepare`：银光落刃（先起跳到 110px 高）、后跳斩（先后跳）、流心:跃（测试时自动在顶点追加 X）。
- 条件派生技（逆转反击、连突刺、银光落刃、空中连斩、后跳斩、里·鬼剑术、流心:刺/跃/升）的 `usable_states` 不含 STAY，
  所以不参加地面搓招测试；它们的派生路径另用临时探针按键验证过（流心→X/C/Z、跑攻→X、后跳→X、跳跃→Z、跳攻→X、
  普攻 X×N→里·鬼剑术、被背击→Z、↓↓X 按住挡住正面魔法攻击、三段斩 Z 连按 5 段全中）。

## 未还原 / 简化

- 十字斩出血已接内核异常状态；流心:刺“对异常状态敌人增伤”、光剑 / 钝器精通的感电 / 眩晕（非太刀）未接。
- 拔刀斩：决斗场开场冷却 18 秒已由内核处理；“攻击目标数增伤”在 1v1 时为 sd(5)=0%。
- 拔刀斩无敌、觉醒全程霸体、上挑霸体时长等都是估值；60 版拔刀斩按 obj 判定框实现为**原地**大范围斩击，没有做位移冲刺。
- 原版没有上挑、银光落刃、后跳斩的专用人物动作（ani 由程序组合），分别借用 attack3、jumpattack 的帧。
- 觉醒的 “24 把剑” 简化为 12 次插地判定 + 5 次剑阵斩；`[static data]` 大部分含义未确认。
- 流心架势的维持时间/取消规则、MP 维持消耗是推测；架势中其它指令技能也可以取消架势（`cancelable_by_skill=true`）。
- 卡赞的力量/智力 buff 按假设的基础力量换算成攻击力百分比；队友加成（2v2）未做。
- 格挡 / 背击按投射物自身位置判方向（内核 apply_hit 传入 from_object）。

## 建议公共内核修改（未改动 common/）

1. `DnfCharacter._update_state` 只在 `cur_skill.cancelable_by_skill` 时检测技能，无法表达“某技能只能被特定技能取消”
   （后跳→后跳斩、流心→刺/跃/升）。建议给 DnfSkill 加 `can_be_canceled_by(skill) -> bool` 覆写点。
2. `take_hit` 缺少“受击前”钩子（格挡、反击、被背击判定），建议加 `pre_take_hit(attacker, info, dmg) -> bool`；
   伤害减免现在要在 take_hit 里重算，world 的连击统计/hit_log 记的是减免前伤害。
3. 投射物命中时 `apply_hit` 传入的是施放者而不是投射物，背击/格挡的方向判断只能用施放者位置；建议传 `from_object`。
4. `DnfSkill.prop()` 不区分 [level property] 的类型：类型为正数时实际应取 `[static data]` 对应项（例：流心:刺多段次数、
   崩山击段数、裂波斩次数），建议在 prop() 内处理。
5. `[cooltime level info] n`（冷却时间在 level info 第 n 列，流心三技能）生成器未解析，建议生成到 skills.json 的 `cool_time_ms`。
6. 缺少攻击框缩放/保持帧的公共工具（本职业放在职业脚本里），可移到 DnfAni / DnfPassiveObject。
