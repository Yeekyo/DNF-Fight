# DNF 60 版战斗内核：角色动作 / 技能 / 出招（GDScript）

从本地客户端 `DNF/DNF60复古版本客户端(先关杀毒再解压)/Script.pvf` 逆向整理，仅供个人学习。
2026-12-12 起从独立工程 `reference/`（后改名 `my resource/`）迁入 `DNF-Fight/dnf/`，作为 `DNF-Fight/` 的战斗内核；逻辑不依赖任何渲染节点。

## 运行

```bash
# 交互沙盒（P1 键盘，P2 木桩，显示判定框）
godot --path game res://tests/dnf/sandbox.tscn
# 冒烟测试：基础动作 + 每个主动技能 + 搓招触发
godot --headless --path game -s res://tests/dnf/smoke_dnf.gd -- [swordman_weaponmaster fighter_striker gunner_ranger mage_elementalist]
# 重新生成数据（改了生成器或 data_extra.txt 之后）
tools/.venv/bin/python -I tools/build_reference.py [职业id ...]   # 输出到 DNF-Fight/dnf/<职业>/data/
```

沙盒按键：方向键移动（双击跑）、X 普攻、C 跳、Z 技能键、Space BUFF 键；A S D F G H Q W E R T Y 是快捷栏；
Tab 换职业、F3 换木桩职业、Backspace 复位、F2 开关判定框。

## 目录

```
DNF-Fight/dnf/
├─ common/                     公共内核（所有职业共用）
│  ├─ dnf_const.gd             物理/时序常量（原版写在 exe 里，全部是估值，待录像校准）
│  ├─ dnf_data.gd              读取生成的 JSON
│  ├─ dnf_ani.gd               .ani 播放：帧延迟、攻击框/受击框、[DAMAGE TYPE]、[SET FLAG]、保持帧
│  ├─ dnf_box.gd               3D 判定框（x 横向 / y 纵深 / z 高度）
│  ├─ dnf_attack_info.gd       .atk 攻击信息（反应、推力、浮空力、属性……）
│  ├─ dnf_input.gd             按键历史 + skl [command] 搓招匹配
│  ├─ dnf_character.gd         角色：基础动作状态机、物理、受击反应、技能调度、抓取
│  ├─ dnf_skill.gd             技能基类
│  ├─ dnf_passive_object.gd    投射物 / 召唤物（.obj）
│  ├─ dnf_world.gd             对战世界：命中判定、伤害公式、决斗场连击修正、调试绘制
│  ├─ skills/                  全职业通用技能：后跳、受身蹲伏、跃翔、基础精通、生命之源
│  └─ data/pvp_rules.json
├─ swordman_weaponmaster/      剑魂（鬼剑士 growtype 1，觉醒：剑圣）
├─ fighter_striker/            散打（女格斗家 growtype 2，觉醒：武神）
├─ gunner_ranger/              漫游枪手（男神枪手 growtype 1，觉醒：枪神）
├─ mage_elementalist/          元素师（女魔法师 growtype 1，觉醒：大魔导师）
│  ├─ <职业id>.gd              职业角色脚本（extends DnfCharacter，普攻/跑攻/跳攻等职业差异）
│  ├─ skills/<skl名>.gd        每个技能一个脚本（extends DnfSkill），文件名 = skl 文件名
│  ├─ README.md                技能实现说明（指令、帧事件、数值来源、估值项）
│  ├─ SKILLS.md                技能数据表（自动生成）
│  ├─ data_extra.txt           生成器名字匹配漏掉的 pvf 文件（可选）
│  └─ data/                    自动生成，勿手改
│     ├─ character.json        chr 基础值、公平决斗场属性、motion 表、技能列表
│     ├─ skills.json           每个技能：指令、决斗场 CD/MP/[static data]/[level info] 当前等级行、相关文件
│     ├─ ani/                  动作帧数据（已合并武器图层的攻击框；有 .[pvp].ani 时记录 pvp_variant）
│     ├─ atk/                  攻击信息（[pvp] 段单独保存，读取时覆盖）
│     └─ obj/                  passive object
（测试在 DNF-Fight/tests/dnf/：smoke_dnf.gd 冒烟、sandbox 交互、probe_dnf.gd 调试）
```

## 逆向来源与对应关系

| 原版 | 位置 | 本实现 |
|---|---|---|
| 职业基础值、动作表 | `character/<job>/<job>.chr` 的 `[xxx motion]`、`[attack info]`、`[etc motion]` | `data/character.json` → `DnfCharacter.motion()` |
| 公平决斗场属性 | `etc/fairpvpstat.etc`（按 job/growtype） | `character.json.fair_pvp_stats` → `DnfCharacter.stat()` |
| 决斗场技能等级 | `etc/pvpskilltree/<job>.etc`（60 级） | `skills.json[*].level` |
| 技能数值 | `skill/<job>/<名>.skl` 的 `[pvp]` 段（无则通用段）`[level info]`/`[static data]`/`[cool time]`/`[consume MP]` | `DnfSkill.lv(i)` / `sd(i)` / `prop(i)` / `cool_ms()` / `mp_cost()` |
| 出招指令 | `.skl` `[command]` | `DnfInput.parse_command()` / `match_command()` |
| 动作帧、判定框 | `character/<job>/animation/*.ani`（二进制，`tools/ani.py` 解析）＋武器图层 `equipment/character/<job>/weapon/<type>/<layer>/*.ani` | `data/ani/` → `DnfAni` |
| 决斗场专用动作 | `*.[pvp].ani` | `DnfData.ani()` 自动优先 |
| 攻击信息 | `character/<job>/attackinfo/*.atk` | `data/atk/` → `DnfAttackInfo` |
| 投射物/召唤物 | `passiveobject/character/<job>/*.obj` | `data/obj/` → `DnfPassiveObject` |
| 连击伤害修正 | `etc/pvprevisiontable/combodamagerevisiontable.etc` | `DnfWorld.combo_factor()` |

**没有的东西**：原版技能的“行为逻辑”（位移距离、多段节奏、派生条件、投射物速度、抓取过程等）写在客户端 exe 的 C++ 里，
PVF 只有数据。各技能脚本里的行为是根据 ani 帧数据（帧数、延迟、`[SET FLAG]`、攻击框出现的帧）、atk/obj 数据、
skl 说明文字和 60 版实际表现还原的，凡是推测的数值都在代码里标了“估”。客户端 exe 已在裁剪时删除，没有做反汇编。

## 坐标、单位、时间

- 坐标：x 横向、y 纵深（向下为正）、z 高度（向上为正），像素。屏幕位置 = (x, y − z)。
- 速度 px/s，时间 ms，逻辑帧 60Hz（`DnfConst.TICK_MS`）。
- 判定框 `[x, y, z, w, d, h]`，朝右为准，朝左时 x 镜像（`DnfBox.to_world`）。
- 攻击命中条件：攻击框与受击框的 3D AABB 相交（含纵深）。

## 写技能脚本的约定（给各职业目录用）

```gdscript
extends DnfSkill
## <ID> <中文名>  指令：<command_explain>
## 数值：lv(0)=… lv(1)=… sd(0)=…（写清每列含义，来自 skl [level property] 说明）

func setup() -> void:                 # 可选：设置 usable_states / cancelable_by_skill
	usable_states = [DnfCharacter.State.JUMP]

func on_start() -> void:              # 必须：播放动作、设置攻击信息
	play("tripleslash1")              # = "animation/tripleslash1"，自动优先 .[pvp] 版本
	set_attack("tripleslash1", prop(0), prop(1))   # 攻击信息 + 威力(% , 固定值)
	move_forward(300.0)               # 估：滑步速度

func on_frame(i: int, f: Dictionary) -> void:   # 帧事件（f.flag = [SET FLAG]）
	if f.get("flag", -1) == 1: spawn("momentaryslashwave", Vector3(60, 0, 0), {"vel": Vector3(500, 0, 0)})

func on_ani_end() -> void:            # 多段：切下一段或 finish()
	finish()
```

- 技能脚本只用 `owner`（DnfCharacter）公开的方法：`play_ani / set_attack / spawn_object / grab / hold_target /
  release_target / reset_hits / skill_goto / end_skill`，以及 `pos / vel / facing / inp / ani / cur_atk / mods`。
- 条件派生技（“前冲攻击中按 X”“流心中按 Z”“跳跃中按 Z”）：覆写 `setup()` 的 `usable_states`、`extra_condition()`、
  `want_trigger()`，并把 `trigger_priority()` 设高于普通指令。
- 冷却：默认释放即开始；原版“结束后才计算冷却”的技能在 `on_end` 里再 `start_cooldown()`。
- 投技：`owner.grab(target)` 成功后每帧 `owner.hold_target(target, offset)`，结束用
  `owner.release_target(target, info)` 结算落地伤害。
- 冒烟测试钩子（可选）：`func smoke_prepare(target)` 在强制释放前做准备（例如先起跳、先进入流心状态）。

## 已知限制

- `DnfConst` 中的物理与时序常量全部是估值；伤害公式里的防御、属性、固定伤害换算是 DNF 通用公式的近似。
- 连击修正表的含义（阈值是伤害占比还是连击数）是推测，见 `DnfWorld.combo_factor()`。
- 只做判定与逻辑，沙盒用判定框调试绘制，没有接入精灵图（图像资源在 `DNF-Fight/assets_gen/img`，ani 帧里保留了 `img` 字段，可直接接）。
- 公平决斗场属性里的攻速/移速/施放速度换算方式未确认，`DnfConst.USE_STAT_SPEED=false` 时一律按 1.0 播放。

## 内核待办（各职业实现时提出，目前在职业脚本里各自绕开）

- 通用异常状态与限时 buff 系统（减速、冰冻、眩晕、感电、失明、出血；驱散），现在散打/枪手/元素师各有一份计时器。
- 受击前钩子 `pre_take_hit`（格挡、护盾减伤后再计入连击统计），受击时传入攻击来源对象（投射物位置判背击、远程格挡）。
- `DnfSkill.can_be_canceled_by(skill)`：表达“只能被特定派生技取消”（后跳→后跳斩、流心→刺/跃/升、龙牙→天击）。
- 公开的范围判定 `area_hit()`、只判框不结算的抓取检测 `find_grab_target()`。
- `DnfPassiveObject`：判定框缩放（范围/大小比率）、可受击/可阻挡物件（冰墙、人偶、分身、召唤物本体）、无动画对象、切换动画/攻击信息。
- 跑攻等动作里的保持帧由程序退出（元素师在职业脚本里覆写了）。
- 生成器解析 `[cooltime level info]`；atk 的 `hit_info` 硬直倍率、`knock_back`。
