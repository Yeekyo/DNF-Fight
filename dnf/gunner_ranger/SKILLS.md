# 漫游枪手 技能数据表（自动生成，勿手改）

来源：`character/gunner/gunner.chr` + 公平决斗场技能树等级。数值取 `[pvp]` 段，没有时取通用段。

| ID | key | 名称 | 类型 | Lv | 指令 | CD(ms) | MP | level row | anis | atks | objs |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 3 | windmill | 回旋踢 | active | 33 | 操作指令 : ↓↓ + X | 6000 | 100.55 | [103, 1, 22, 128] | 3 | 2 | 1 |
| 4 | aerialknee | 膝撞 | active | 10 | 操作指令 : Z | 2000 | 12.24 | [158, 20, 516, 33] | 1 | 1 | 1 |
| 5 | headshot | 爆头一击 | active | 25 | 操作指令 : →→ + Z | 8000 | 211.9 | [421, 29, 244, 47] | 8 | 2 | 0 |
| 6 | punisher | 踏射 | active | 10 | 操作指令 : →↓ + Z | 6000 | 44.87 | [54, 112, 4] | 0 | 0 | 0 |
| 7 | fastknee | 瞬踢 | active | 33 | 操作指令 : ↓→ + Z | 5000 | 121.1 | [186, 33, 128, 80, 2655, 123, 217] | 1 | 1 | 1 |
| 8 | risingwindmill | 起身回旋踢 | passive | 1 | 操作指令 : (前冲攻击后或倒地时) X | None | None | [] | 0 | 0 | 0 |
| 9 | randomshoot | 乱射 | active | 16 | 操作指令 : →←→ + X(X连按) | 25000 | 391.3 | [64, 12, 20] | 2 | 0 | 0 |
| 10 | bulletguard | 远程格挡 | active | 10 |  | 250 | 124.47 | [82, 67] | 1 | 0 | 0 |
| 11 | fastshoot | 快速拔枪 | active | 8 | 操作指令 : ↑ + X | 2000 | 21.79 | [800] | 0 | 0 | 0 |
| 12 | gatling | M-137格林机枪 | active | 15 | 操作指令 : ↓→ + X(X连按) | 5000 | 52.89 | [16, 200, 2000, 20] | 0 | 0 | 4 |
| 13 | flamethrower | M-3喷火器 | active | 25 | 操作指令 : ←↓→ + X | 7000 | 165.7 | [39, 3000, 300, 122, 46] | 0 | 0 | 4 |
| 14 | aerialgatling | BBQ | active | 10 | 操作指令 : ↓↑ + Z | 8000 | 68.09 | [12, 14] | 0 | 0 | 1 |
| 20 | turningshoot | 回头一击 | active | 1 | 操作指令 : ←→→ + Z | 8000 | None | [120] | 0 | 0 | 0 |
| 22 | reducerevolverdelay | 左轮精通 | passive | 10 |  | None | None | [30, 20] | 0 | 0 | 0 |
| 23 | reducerevolverreload | 快速填装 | passive | 1 |  | None | None | [20] | 0 | 0 | 0 |
| 26 | countershoot | 复仇反击 | active | 28 | 操作指令 : (被攻击中) + Z | 30000 | 105.87 | [341, 134, 170, 80, 1420] | 2 | 1 | 0 |
| 27 | robotrx78 | RX-78追击者 | active | 15 | 操作指令 : ↓(按住状态下)+Z | 2500 | 23.82 | [33, 234, 7000, 23] | 0 | 0 | 3 |
| 30 | silverbullet | 银弹 | active | 15 | 操作指令 : → + Space | 10000 | 161.45 | [10, 44, 23] | 0 | 0 | 0 |
| 33 | stayonjumpshoot | 空中射击 | active | 10 | 操作指令 : ↑↑ + Space | 30000 | 67.95 | [10000, 10, 4, 6, 3, 2, 7] | 0 | 0 | 0 |
| 35 | airraid | 浮空截击 | active | 20 | 操作指令 : ([回旋踢]动作中) 方向键 | 12000 | 151.88 | [200, 100, 59, 180, 90] | 3 | 3 | 1 |
| 37 | highanglesliding | 浮空铲 | active | 10 | 操作指令 : ↓↓ + Space | 25000 | 67.95 | [50000, 516] | 0 | 0 | 0 |
| 47 | liftshot | 浮空弹 | active | 20 | 操作指令: →(按住状态下)+Z | 6000 | 42.9 | [579, 75, 275, 29] | 0 | 0 | 0 |
| 55 | armormasteryleatherrg | 漫游枪手：皮甲专精 | passive | 1 |  | None | None | [] | 0 | 0 | 0 |
| 56 | grenadenone | G-14 手雷 | active | 25 | 操作指令 : →↑ + Z | 5000 | 178.7 | [170, 260] | 1 | 0 | 17 |
| 64 | desperado | 疯狂屠戮 (觉醒) | active | 1 | 操作指令 : ↑↑↓↓ + Z | 145000 | 1000.0 | [14, 0, 20, 30, 28, -400, 14, 21] | 6 | 1 | 0 |
| 66 | markofdeath | 死亡印记 | passive | 1 |  | None | None | [20, 10000, 0] | 0 | 0 | 0 |
| 169 | backstep | 后跳 | active | 1 | 操作指令 : ↓(按住状态下)+C | None | 1 | [] | 0 | 0 | 0 |
| 174 | basicattackup | 基础精通 | passive | 80 |  | None | None | [0, 0, 0, 0, 0, 0, 0] | 0 | 0 | 0 |
| 175 | jumppowerup | 跃翔 | active | 6 | 操作指令 : ↑ + Space | 15000 | 21.16 | [9000] | 0 | 0 | 0 |
| 190 | quickstanding | 受身蹲伏 | active | 1 | 操作指令 : (倒地状态下) C | 20000 | 1.0 | [1500, 100] | 0 | 0 | 0 |
| 195 | basichpmaxup | 生命之源 | passive | 14 |  | None | None | [2400] | 0 | 0 | 0 |
