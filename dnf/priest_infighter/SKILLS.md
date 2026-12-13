# 蓝拳圣使 技能数据表（自动生成，勿手改）

来源：`character/priest/priest.chr` + 公平决斗场技能树等级。数值取 `[pvp]` 段，没有时取通用段。

| ID | key | 名称 | 类型 | Lv | 指令 | CD(ms) | MP | level row | anis | atks | objs |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 | antiairupper | 空斩打 | active | 1 | 操作指令 : Z | 2000 | 6.0 | [66, 350, 17] | 1 | 1 | 2 |
| 2 | ducking | 俯冲 | active | 1 | ([意念驱动]状态下) Z | 1300 | 1 | [150, 50, 500] | 5 | 3 | 0 |
| 3 | sway | 摆动 | active | 1 | 操作指令 : ↓↓ + C | 1300 | 1 | [150, 50, 500] | 1 | 0 | 0 |
| 7 | striking | 武器祝福 | active | 10 | 操作指令 : →→ + Space | 20000 | 29.48 | [120000, 10, 30, 24] | 0 | 0 | 0 |
| 8 | smasher | 虎袭 | active | 10 | 操作指令 : →↓ + Z | 6000 | 33.13 | [72, 72, 46, 46, 36, 36] | 3 | 3 | 1 |
| 11 | quakearea | 落凤锤 | active | 1 | 操作指令 : ↑↓ + Z | 6000 | 28.0 | [33, 73, 250] | 2 | 1 | 1 |
| 13 | willdriver | 意念驱动 | active | 4 | 操作指令 : ↑↓ + Space | 15000 | 1.63 | [10, 50, 0, 0, 10] | 2 | 0 | 1 |
| 14 | technicalmastery | 技巧精通 | passive | 10 |  | None | None | [30, 5, 30, 30, 45, 8, 36, 6] | 0 | 0 | 0 |
| 16 | corkscrewmastery | 拳技精通 | passive | 10 |  | None | None | [200, 200, 200, 200, 200, 200, 200, 200] | 0 | 0 | 0 |
| 29 | extendedpunch | 拳气 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 30 | holycounter | 神圣反击 | active | 8 | 操作指令 : ↓↓ + Z | 6000 | 33.14 | [256, 22] | 2 | 1 | 0 |
| 31 | gorgeouscombination | 圣拳连击 | active | 25 | 操作指令 : →→ + Z | 8000 | 190.04 | [150, 188, 214, 25, 1846] | 1 | 3 | 0 |
| 33 | choppinghammer | 破碎之捶 | active | 20 | 操作指令 : ([摆动]动作中) X | 8000 | 159.83 | [217, 140, 397] | 1 | 1 | 1 |
| 35 | shadowboxer | 幻影化身 | active | 15 | 操作指令 : ←→ + Space | 35000 | 45.22 | [10000, 11, 11] | 0 | 0 | 1 |
| 36 | doubleshadowboxer | 双重幻影 | passive | 1 |  | None | None | [1, 50] | 0 | 0 | 0 |
| 42 | quickparry | 急速闪避 | passive | 10 |  | None | None | [421, 193, 193, 193, 154, 154, 154, 177] | 0 | 0 | 0 |
| 56 | duckingstraight | 俯冲直拳 | active | 25 | 操作指令:([俯冲]动作中)→+X | 4500 | 79.91 | [366] | 1 | 1 | 0 |
| 57 | duckingbodyblow | 俯冲腹拳 | active | 31 | 操作指令:([俯冲]动作中)↓+X | 4500 | 95.39 | [222, 2028, 153, 80, 1517] | 1 | 1 | 0 |
| 58 | duckingupper | 俯冲翔拳 | active | 25 | 操作指令:([俯冲]动作中)↑+X | 4500 | 79.91 | [460, 424] | 1 | 1 | 0 |
| 61 | luckystraight | 直拳冲击 | active | 20 | 操作指令: →(按住状态下)+Z | 3000 | 53.28 | [104, 208, 3, 462, 9, 18] | 1 | 1 | 0 |
| 63 | secondupper | 勾拳追击 | active | 20 | 操作指令 : (前冲攻击中) X | 2000 | 30.38 | [196, 531, 24] | 2 | 1 | 0 |
| 64 | grasphandofanger | 恶魔之手 | active | 1 | 操作指令 : ↓→ + Z | 6000 | 28.0 | [27, 54, 100, 11, 1000] | 0 | 0 | 1 |
| 76 | divinecrush | 圣拳捶击 | active | 10 | 操作指令 : →↑ + Z | 8000 | 28.3 | [74, 74] | 1 | 1 | 1 |
| 77 | sidewind | 瞬拳 | active | 15 | 操作指令 : ←→ + Z | 9000 | 64.41 | [256, 56] | 2 | 2 | 0 |
| 78 | machinegunjab | 刺拳猛击 | active | 15 | 操作指令 : ↑→→ + Z | 10000 | 150.64 | [31, 93, 113] | 6 | 5 | 0 |
| 87 | dryout | 极限燃烧 | passive | 1 |  | 33000 | None | [5, 100] | 0 | 0 | 0 |
| 90 | bigbangpunch | 泯灭神击 (觉醒) | active | 1 | 操作指令 : ↑↑↓↓ + Z | 140000 | 800.0 | [47, 66, 71, 99, 94, 132, 142, 198] | 5 | 5 | 0 |
| 91 | armormasterylightif | 蓝拳圣使的轻甲精通 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 169 | backstep | 后跳 | active | 1 | 操作指令 : ↓(按住状态下)+C | None | 1 | [] | 0 | 0 | 0 |
| 174 | basicattackup | 基础精通 | passive | 80 |  | None | None | [0, 0, 0, 0, 0, 0, 0] | 0 | 0 | 0 |
| 175 | jumppowerup | 跃翔 | active | 6 | 操作指令 : ↑ + Space | 15000 | 21.16 | [9000] | 0 | 0 | 0 |
| 190 | quickstanding | 受身蹲伏 | active | 1 | 操作指令 : (倒地状态下) C | 20000 | 1.0 | [1500, 100] | 0 | 0 | 0 |
| 195 | basichpmaxup | 生命之源 | passive | 14 |  | None | None | [2400] | 0 | 0 | 0 |
