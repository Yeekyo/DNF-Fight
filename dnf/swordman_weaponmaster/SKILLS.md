# 剑魂 技能数据表（自动生成，勿手改）

来源：`character/swordman/swordman.chr` + 公平决斗场技能树等级。数值取 `[pvp]` 段，没有时取通用段。

| ID | key | 名称 | 类型 | Lv | 指令 | CD(ms) | MP | level row | anis | atks | objs |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | guard | 格挡 | active | 5 | 操作指令 : ↓↓ + X | 2000 | 3.08 | [400, 120, 80, 35, 50] | 1 | 0 | 1 |
| 4 | lightswordmastery | 光剑精通 | passive | 1 |  | None | None | [24, 6, 27, 358, 105, 23, 5000, 6] | 0 | 0 | 0 |
| 5 | hardattack | 鬼斩 | active | 25 | 操作指令 : ↑(按住状态下)+Z | 6000 | 87.74 | [554, 44] | 2 | 3 | 1 |
| 7 | hitback | 逆转反击 | active | 13 | 操作指令 : (被背击时)  Z | 25000 | 28.12 | [300, 172] | 1 | 1 | 0 |
| 8 | tripleslash | 三段斩 | active | 15 | 操作指令: →(按住状态下)+Z | 8000 | 91.58 | [88, 132, 176, 9, 13, 18] | 5 | 6 | 0 |
| 9 | momentaryslash | 拔刀斩 | active | 17 | 操作指令 : ←↓→ + Z | 18000 | 267.45 | [477] | 2 | 2 | 4 |
| 11 | dashattackmultihit | 连突刺 | active | 10 | 操作指令 : (前冲攻击中) X | 1000 | 16.09 | [156, 45, 13] | 3 | 3 | 1 |
| 12 | shortswordmastery | 短剑精通 | passive | 1 |  | None | None | [14, 3, 60, 300, 42, 80, 17, 1200] | 0 | 0 | 0 |
| 13 | blademastery | 太刀精通 | passive | 1 |  | None | None | [13, 3, 350, 30, 75, 0, 0, 0] | 0 | 0 | 0 |
| 14 | heavyswordmastery | 巨剑精通 | passive | 1 |  | None | None | [12, 3, 54, 22, 64, 17, 1080, 16] | 0 | 0 | 0 |
| 15 | bluntmastery | 钝器精通 | passive | 1 |  | None | None | [12, 4, 350, 15, 60, 15, 30, 100] | 0 | 0 | 0 |
| 16 | ashenfork | 银光落刃 | active | 30 | 操作指令 : (跳跃状态下) Z | 5000 | 364.44 | [198, 198, 128] | 0 | 1 | 2 |
| 17 | jumpattackmulti | 空中连斩 | active | 1 |  | None | 10.0 | [180] | 2 | 0 | 0 |
| 20 | normalwave | 地裂 · 波动剑 | active | 25 | 操作指令 : ↓→ + Z | 4500 | 69.52 | [51, 121, 102] | 13 | 5 | 8 |
| 25 | khazan | 刀魂之卡赞 | active | 8 | 操作指令 : → + Space | 20000 | 65.71 | [75, 20000, 75] | 17 | 9 | 3 |
| 27 | weaponmasteryup | 武器奥义 | passive | 7 |  | None | None | [9, 9, 9, 9, 8] | 0 | 0 | 0 |
| 33 | equiplightsword | 光剑掌握 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 37 | fastequip | 疾影手 | passive | 1 |  | None | None | [50] | 0 | 0 | 0 |
| 46 | upperslash | 上挑 | active | 10 | 操作指令 : Z | 2000 | 12.24 | [158, 500, 100, 40] | 1 | 2 | 0 |
| 49 | backstepcutter | 后跳斩 | active | 1 | 操作指令 : ([后跳]动作中) X | 2000 | 3 | [] | 0 | 0 | 0 |
| 58 | vaneslash | 裂波斩 | active | 10 | 操作指令 : →↑ + Z | 6000 | 57.83 | [50, 71, 40, 4] | 2 | 3 | 2 |
| 64 | gorecross | 十字斩 | active | 25 | 操作指令 : ←→ + Z | 3000 | 70.22 | [141, 175, 431, 65, 2000, 148, 141, 27] | 1 | 2 | 2 |
| 65 | hopsmash | 崩山击 | active | 6 | 操作指令 : →↓ + Z | 8000 | 26.64 | [40, 36, 358, 22, 10000, 29, 215, 322] | 2 | 2 | 2 |
| 67 | weaponcombo | 里·鬼剑术 | active | 1 |  | 2000 | 1.0 | [10, 897, 0] | 15 | 15 | 0 |
| 68 | chargecrash | 破军升龙击 | active | 25 | 操作指令 : ←→→ + Z | 13000 | 289.13 | [192, 287] | 6 | 6 | 2 |
| 86 | hundredsword | 极 · 鬼剑术 (暴风式) (觉醒) | active | 1 | 操作指令 : ↑↑↓↓ + Z | 145000 | 980.0 | [59, 39, 237, 0, 0, 0] | 12 | 1 | 1 |
| 91 | defensedownoncritical | 极 · 鬼剑术 (斩铁式) | passive | 1 |  | None | None | [211] | 0 | 0 | 0 |
| 94 | armormasterylightwm | 剑魂：轻甲专精 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 105 | flowmind | 流心 | active | 1 |  | 2000 | 20 | [] | 10 | 6 | 1 |
| 107 | flowmindone | 流心 : 刺 | active | 15 | 操作指令 : ([流心] 动作中) X | 4006 | 80.72 | [83, 4006, 279, 50] | 10 | 6 | 1 |
| 108 | flowmindtwo | 流心 : 跃 | active | 15 | ([流心]动作中)C，(追加操作)X | 5152 | 94.93 | [181, 5152, 83, 293] | 10 | 6 | 1 |
| 109 | flowmindthree | 流心 : 升 | active | 15 | 操作指令 : ([流心]动作中)  Z | 7926 | 139.28 | [171, 7926] | 10 | 6 | 1 |
| 169 | backstep | 后跳 | active | 1 | 操作指令 : ↓(按住状态下)+C | None | 1 | [] | 0 | 0 | 0 |
| 173 | armormasteryheavy | 剑士 : 重甲精通 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 174 | basicattackup | 基础精通 | passive | 80 |  | None | None | [0, 0, 0, 0, 0, 0, 0] | 0 | 0 | 0 |
| 175 | jumppowerup | 跃翔 | active | 6 | 操作指令 : ↑ + Space | 15000 | 21.16 | [9000] | 0 | 0 | 0 |
| 190 | quickstanding | 受身蹲伏 | active | 1 | 操作指令 : (倒地状态下) C | 20000 | 1.0 | [1500, 100] | 0 | 0 | 0 |
| 195 | basichpmaxup | 生命之源 | passive | 14 |  | None | None | [2400] | 0 | 0 | 0 |
