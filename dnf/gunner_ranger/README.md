# 漫游枪手（男神枪手 growtype 1，武器左轮，觉醒：枪神）

数据：`character/gunner/gunner.chr` + `etc/fairpvpstat.etc`（job 2 / grow 1）+ 决斗场技能树等级；
技能数值取 skl 的 `[pvp]` 段（没有时用通用段，SKILLS.md 的 level_info_from 列）。
`data_extra.txt` 补了生成器漏掉的：左轮子弹对象（up/down/jumpbulletrevolver.obj + BulletRevolver/JumpBulletRevolver.atk）、
踏射冲击波 treadshootsub.obj、手雷爆炸 GrenadeNone.atk。

冒烟：`godot --headless --path game -s res://tests/dnf/smoke_dnf.gd -- gunner_ranger` → SMOKE OK。

## 职业脚本 `gunner_ranger.gd`

内核默认普攻是近战连段，枪手不适用，全部覆写：

| 动作 | 实现 | 数据 / 估值 |
|---|---|---|
| 普攻（左轮射击） | X 一次一枪、按住 X 连射。第 1 发 attack1（拔枪 100ms 后第 1 帧开火），第 2 发 attack2（另一只手，第 3 帧开火），之后两架势交替、直接从开火帧开始。两 ani 末帧都是 10000ms 保持帧 → 程序控制“开火后延迟 → 等下一次 X → 超时收枪”。弹夹打空自动换弹（reload.ani）。按住 ↑/↓ 开火 = 上射/下射（attack{1,2}shootup/down，从第 1 帧开始）。 | 平射：attack1/attack2.atk（[down] 击倒，-30%/-20%）；上/下射：BulletRevolver.atk（[pvp] -12%）。子弹对象 bulletpistol.ani 自带攻击框。估：子弹速度 1500、射程 600、枪口 (30,0,78)、开火后延迟 200ms、等待 250ms、弹夹 6 发、上射/下射角度。 |
| 跳攻（跳射） | 空中按 X 向斜下开枪（jumpbulletrevolver.obj），jumpattackright/left 交替，保持在 jumpattackready（保持帧）等下一发，超时 jumpattackend 后下落。每发给少量向上速度 + 降低重力（滞空）。 | JumpBulletRevolver.atk。估：上限 5 发/跳、间隔 110ms、重力 ×0.55（空中射击 buff ×0.3）、射角。 |
| 跑攻（滑铲） | 内核默认流程（dashattack.[pvp].ani 全程攻击框），初速提高。浮空铲 buff 期间浮空力 × 比率、方向改为挑起。 | dashattack.atk。估：滑铲初速 480。 |
| 平射打不到躺地目标 | 子弹在 z≈44~84 飞行，倒地受击框只有 25 高，自然打不到；倒地追击要用下射（与原版一致）。 | |
| 左轮被动 | `mods.revolver_delay_reduce`（左轮精通 -30% 开火后延迟）、`mods.revolver_reload_pct`（快速填装 +20% 换弹速度）。 | 穿刺力 +20% 没有对应机制，不生效。 |
| 银弹 | `mods.silver_bullets` 剩余发数：普攻/跳射子弹命中时追加一次光属性魔法 [none] 伤害（来源记 silverbullet）。 | |
| 远程格挡 | 格挡中被“非近战判定”（info 不是攻击者当前 cur_atk：投射物、程序结算）从正面击中 → 伤害按吸收率减免、无硬直（覆写 take_hit）。 | |

技能用的工具方法：`fire_bullet()`（投射物子弹，向下飞的落地消失）、`area_hit()`（即时范围判定，复制了 DnfWorld 的可命中条件）、
`shoot_basic()`、`nearest_enemy()`、`add_timer()` / `set_buff()`（限时 buff）。

## 技能表

[level property] 里类型 0 的占位符取的是 **[static data]**（不是等级列），`DnfSkill.prop()` 不区分，
这些地方脚本里直接用 `sd(i)`（踏射发数、格林上限、BBQ 发数、浮空截击次数、复仇反击时间窗）。

| ID | 技能 | 指令 | 实现要点 | 数据来源 | 估值 |
|---|---|---|---|---|---|
| 3 | windmill 回旋踢 | ↓↓+X；学了起身回旋踢时，滑铲后半段 / 倒地时按 X | windmillroll 播 prop(1)=2 遍（每遍一次判定，速度 ×1.22）→ windmillstand。学了浮空截击：回旋中方向键移动，命中后按 Z 直接启动 airraid | windmillroll.[pvp].ani、windmill.atk；128%+103 | 起身回旋踢在滑铲进度 ≥40% 才可用 |
| 4 | aerialknee 膝撞 | Z | aerialknee.[pvp].ani（首帧霸体），前冲小步 | aerialknee.atk；158%+33，速度 +20% | atk 的 lift 1600 量级异常，改为 300 × 浮空力比率 147%；前冲速度 |
| 5 | headshot 爆头一击 | →→+Z | multiheadshotready（×1.8 速）→ multiheadshotshoot1 第 1 帧发射穿透子弹 | attack1.atk（击倒）+ 421% | 60 版无专用 ani，借用多重爆头的动作；子弹速度/射程/推力；暴击、穿刺无机制 |
| 6 | punisher 踏射 | →↓+Z | trytread 判定命中即抓取 → treadshoot，第 8 帧保持期间对被踩目标结算 sd(0)=5 发，每发生成冲击波 treadshootsub（不打被踩者）→ 第 12 帧跳过 → 放开并以冲击波信息结算（击倒） | trytread/treadshoot.ani、BulletRevolver.atk 54%+4、treadshootsub.atk 固定 112 | 射击间隔 130ms、踩住位置 |
| 7 | fastknee 瞬踢 | ↓→+Z | fastknee.ani ×1.33，改为水平击退，强制硬直 × 击退时间比率；12.8% 几率眩晕（延长硬直 2.655s 模拟） | fastknee.atk；217%+186 | 击退推力 260、硬直基准 400ms |
| 9 | randomshoot 乱射 | →←→+X（X 连按） | randomshoot.ani 4 个 15000ms 保持帧 = 4 个射击姿势，发数平均分到各姿势；连按 X 每次 +1（12→20） | 64%/发；BulletRevolver.atk | 射击间隔 55ms、半径 sd(0)=250 当作判定范围 |
| 10 | bulletguard 远程格挡 | 无（快捷栏） | bulletguard.ani 期间格挡（见上） | 吸收 82% / 67%（无 [pvp] 段） | 持续 = ani 长度 |
| 11 | fastshoot 快速拔枪 | ↑+X | attack1 ×1.8 速，第 1 帧开一枪普攻平射（来源记本技能），120ms 后结束，可接普攻连射 | 拔枪速度 +80% | 收招 120ms |
| 12 | gatling M-137 格林机枪 | ↓→+X（X 连按）；按住 ↑ 为对空 | 取枪（rapid1 调到 0.2s）→ rapid2 循环射击 → once2 收枪；基础 10 发，连按 X 加到 20 发，2 秒上限 | subweaponbulletgatlingfront/up.obj；20%+16 | 子弹速度/射程/枪口；基础发数 = sd(0) |
| 13 | flamethrower M-3 喷火器 | ←↓→+X | 取出 → 生成跟随自身的火焰对象（存活 3s、同一目标 0.3s 判定一次，ani 结束后停在最后一帧的 6 个攻击框）→ 收起 | subweaponbulletflamethrower.obj（火属性）；46%+39 | 火焰高度、强制硬直 = 间隔 × 122% |
| 14 | aerialgatling BBQ | ↓↑+Z | 用膝撞的数值膝撞（aerialknee.gd start_knee）→ 命中则取枪（×2 速）向目标当前位置连射 sd(0)=10 发穿透子弹 | subweaponbulletgatlingaerial.obj；14%+12 | 每发浮空力 110、射速 sd(1)/10 |
| 20 | turningshoot 回头一击 | ←→→+Z | 转身，直接 multiheadshotshoot1 发射爆头子弹，威力 ×1.2 | 复用 headshot.gd | “强化比率 120%”按 ×1.2 理解 |
| 26 | countershoot 复仇反击 | 受击硬直开始 0.7s 内按 Z | countershootready（×1.34 速，霸体）→ countershootshoot（前后两侧攻击框）；17% 几率眩晕 | countershoot.atk；341% | 准备阶段霸体 |
| 27 | robotrx78 RX-78 追击者 | ↓(按住)+Z | setrobot 先 ×0.5 速当 300ms 施放，再放下机器人：无攻击框的追踪对象，接触敌人或 7 秒到时原地切换为 fireexplosion + rx78explosion.atk 爆炸 | 魔法 234%+23 | 机器人是怪物、pvf 无 obj，借用 setrobot.ani；速度 sd(0)=300、接触距离 45 |
| 30 | silverbullet 银弹 | →+Space | buff 动作；之后 10 发普攻/跳射子弹追加 44% 光属性魔法伤害 | | |
| 33 | stayonjumpshoot 空中射击 | ↑↑+Space | buff 10 秒：跳射上限 +4、跳射攻击力 +10%、跳射重力更小 | | 重力倍率 |
| 35 | airraid 浮空截击 | 回旋踢命中后 Z | airraid.[pvp].ani 上踢，自身起跳，命中后再按 Z 可再踢（共 sd(0)=2 次），落地结束；不响应普通搓招（usable_states 为空） | airraid.atk；固定 59 | 攻击力 % 取未被说明引用的 lv(3)=180；自身起跳 sd(2)×1.2、目标浮空力 sd(4)×1.5 |
| 37 | highanglesliding 浮空铲 | ↓↓+Space | buff 50 秒：滑铲命中挑起，浮空力 ×147% | 无 [pvp] level info，用通用段 | |
| 47 | liftshot 浮空弹 | →(按住)+Z | attack1shootdown 从第 1 帧开枪，前方 250px 内最近 1 名敌人即时命中、挑起 | BulletRevolver.atk 改 [down]/挑起；275%+29 | 浮空力 260 × 165%、射程 sd(0)、收招 250ms |
| 56 | grenadenone G-14 手雷 | →↑+Z | throw1 保持 500ms（填装）→ throw2 第 2 帧抛出；手雷飞行中不结算，碰到敌人或落地爆炸（grenadenonebombfloordodge.[pvp].ani 攻击框） | GrenadeNone.atk（[pvp] 浮 350）；固定 170 魔法 | 抛出初速、碰到敌人即爆 |
| 64 | desperado 疯狂屠戮（觉醒） | ↑↑↓↓+Z | ready1 第 6 帧冲击波挑起 → ready2/ready3 两轮前方乱射（每轮 20~30 发，以走速 40% 前进）→ aerial 起跳空中四周乱射 14~21 发 → land（保持帧到落地）→ finish | desperadocrash.atk（改 [down]）固定 18；14% / 28% 每发 | 开场无敌 700ms、冲击波浮空力、乱射判定框、起跳速度 |
| 169/175/190/174/195 | 后跳 / 跃翔 / 受身蹲伏 / 基础精通 / 生命之源 | | 用 `common/skills` 通用脚本 | | |

被动：22 左轮精通、23 快速填装（见上）；8 起身回旋踢（逻辑在 windmill.gd）；55 皮甲专精（公平决斗场不计装备，不生效）。

冒烟里 hits=0 的主动技能：bulletguard（防御）、silverbullet / stayonjumpshoot / highanglesliding（buff）、
backstep / jumppowerup / quickstanding（通用）。

## 未还原 / 简化

- 子弹速度、射程、开火间隔、弹夹、跳射上限与滞空、上/下射角度原版都在 exe 里，全部是估值。
- 爆头一击的暴击率加成已接内核暴击；穿刺力没有对应机制；瞬踢 / 复仇反击眩晕已接内核异常状态（不做眩晕 Lv 抵抗）。
- 爆头一击借用多重爆头（multiheadshot*）的动作；RX-78 机器人本体是怪物，没有实体（无受击、不可被打爆）。
- 远程格挡只挡投射物（受击前钩子按 hit.object 判断），程序结算的范围伤害不算远程。
- 格林机枪/乱射“X 连按”只按按键次数加发数，没有原版的连按速度判定。
- 普攻 ani 里武器图层的攻击框（attack1 第 1~2 帧）只当作枪口位置，不作为近战判定。
- 觉醒乱射的发数用随机数（每次运行结果不同）。
