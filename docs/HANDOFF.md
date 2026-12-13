# SCP：像素收容 — 接手文档

> **最新接手入口：`docs/TAKEOVER-2026-12-13-latest.md`**（当前进度、验证命令、打包与签名、未完成项都在那份；本文是设计与架构手册）。
> 最后更新：2026-12-13
> 工程路径：`E:\mcgame\SCP-Pixel-Containment`
> 引擎：Godot 4.7.2（`config_version=5`，GL Compatibility 渲染）
> 本机现状（2026-12-13）：桌面引擎已换成 **Godot 4.8 stable**（`E:\我的文档\桌面\Godot_v4.8-stable_win64.exe`），项目仍按 4.7 功能集编写，4.8 打开可正常编辑与导出。

---

## 1. 一句话现状

正式版已可完整通关：主菜单进入 → D 级宿舍 → 轻收容 → 重收容 → 地下供能 → O5 应急室 → 三结局。所有系统均通过 headless 冒烟与窗口截图验收，但仍有一批打磨项（见第 9 节）。

### 1.1 本轮改动摘要（2026-12-12/13）

**修复的 Bug**

| 问题 | 根因 | 修法 |
| --- | --- | --- |
| SCP-131 模型/外观错误 | `Entity.VISUALS` 给它用的是经验球贴图（16x16 绿球），和其余实体画风完全不符 | 自绘专属 `assets/textures/entities/scp131_sheet.png`（96x24、4 帧眼荚：瞳孔移动 + 眨眼），`VISUALS.scp_131` 指向它并调整 tint/scale |
| 怪物攻击没反应、血条不动但过一会直接死 | ① SCP-173 在玩家静止时把 `aim_dir` 判成“没看它”，无预警贴脸 100 伤害；② 受击没有任何屏幕/音效反馈；③ 怪物没有血条 | ① 173 视线中断立刻广播+音效、贴脸后 0.45 秒反应窗（期间把视线移回可取消）、鼠标光标指向 173 即算注视、头顶绿/红状态点；② 玩家受击 = 全屏红闪 + 镜头抖动 + 受击音效 + 血条 0.3 秒平滑下降；③ 实体受伤后头顶血条 + 攻击弹跳反馈 |
| SCP-012 乐谱室可以无限刷污染 | `notice` 终端每次按 E 都无条件 `+20 污染` | `terminal.used` 一次性标记：首次 +20，之后只提示“不再产生反应” |
| 键盘/鼠标动作偶发失灵 | `project.godot [input]` 的 `device` 被编辑器写成 16/32 | 全部改回 `-1`，并补齐 `use_5..use_9`、`inventory` 改为 Tab + I |

**新增功能**

- **双栏背包**：物品栏（初始 5 格，每下潜一层 +1，最多 9 格，对应数字键 1-9）+ 背包（27 格 9x3）。功能类自动进物品栏，道具/合成类自动进背包，可手动互转。
- **MC 风格背包面板**：Tab/I 打开（暂停），46x46 槽位网格，除底部一个「关闭」按钮外没有其它按钮（手机端必备出口）；点击物品立即拿起（原格清空、图标跟鼠标）→ 点击目标格放下；按住拖到目标格松手同样生效；拖出面板外松手丢弃；关闭面板自动把手上物品放回。
- **使用限制**：物品必须放进物品栏后按 1-9 使用，背包内不能直接“用”。
- **丢弃与拾取**：Q 键丢物品栏第 1 件（或面板拖出丢弃）；掉落物在地上悬浮 + 绕竖轴自转，靠近显示「E 拾取 xxx」，捡起后按分类自动入栏。
- **死亡重置扩容**：重生时物品栏回到 5 格，第 6 格起的物品转入背包（背包满则留在物品栏避免丢失），本轮扩容进度清零。

**验证记录**：headless 回归覆盖扩容 5→6→7→8→9 / 回浅区不缩 / 死亡收缩并转背包 / 点击拾起放下取消 / 012 只加一次污染 / 173 朝向判定；窗口截图在 `docs/verify/`（`inventory_panel.png`、`inventory_pickup.png`、`hotbar_expand.png`、`scp131_eye_pod.png`、`drop_pickup.png`、`hit_feedback.png`、`entity_hpbar.png`）。

### 1.2 2026-12-13 大改版（本轮，10 项需求）

| 需求 | 落地方式 | 验收 |
| --- | --- | --- |
| 净化水贴图错误 | `data/items.json` 指向的 `assets/textures/items/water.png` 根本不存在（唯一的水贴图在 `blocks/` 下）。用原版药水瓶 + 液体覆盖层合成出真正的 16x16 水瓶图标 | `docs/verify/new_inventory_slots.png` 背包第 1 格可见蓝色水瓶 |
| 合成材料按稀有度改成铁锭→下界合金锭 | 新增 `tier` 字段与四档材料：`scrap_iron`(C 铁锭) → `alloy_ingot`(B 金锭) → `scp148_alloy`(A 钻石) → `netherite_alloy`(S 下界合金锭)；贴图直接从 MC 1.21.11 客户端 jar 提取 `iron/gold/diamond/netherite_ingot.png`。合成台改为 4 条稀有度配方菜单（3 铁→医疗包 / 3 金→钻石合金 / 3 钻石→遮断头盔 / 3 下界合金→下界合金头盔） | headless：铁锭×3 → 医疗包 +1、铁锭清零 |
| 物品放入背包后自动跳到其他格子 | 根因是 `GameState` 用**紧凑数组**存容器：取走一件后全员前移，放置时 `append` 到末尾。改成**定长槽位数组**（`hotbar`/`backpack` 元素为 item_id 或 `""`），新增 `slot_item/slot_find_empty/place_item(index)/exchange_slot`；HUD 拖放改为“点哪个格子就进哪个格子”，空格放进、同种叠加、异种交换（手上换成被换出的物品）。存档升至 **v3**（保存槽位数组），v1/v2 存档自动迁移 | headless 12 项断言全过（放在第 8 格取走后不前移、交换后数量守恒、读档槽位一致） |
| 每一关必须让玩家去打架 | 每层 5 个收容舱各有一道**封锁闸门**（`seal_gate.tscn`，3 格高铁门 + 红色警示条）挡在走廊上；不击败该舱实体闸门永不升起，出口在最后一道闸门之后，物理上无法跳过战斗 | headless：初始闸门关闭 → 靠近触发 → 击杀后 `gate.is_open == true`；玩家位置模拟穿过 |
| 增加更多 SCP 实体 | 新增 6 个实体定义：`scp_682` 不灭孽蜥（再生 Tank）、`scp_457` 燃烧人（灼烧光环）、`scp_966` 无形潜伏者（周期隐身加速）、`scp_035` 笑面面具（召唤傀儡）、`scp_008` 僵尸疫病（孵化活尸群）、`scp_999` 挠痒怪（友善）；实体基类新增 Boss 行为机（dash/rage/corrode/plague/lure/regen/burn/stealth/possess/swarm 10 种） | headless：Boss 生成、`is_boss`、max_hp 覆盖均通过 |
| 每层从左走到右、至少 5 个 SCP | 重写 `data/regions.json`（由 `_work/gen_regions.py` 生成）：56x17 长条地图，左边 `P` 出生点，中间 3 格高走廊，左右交替 5 个收容舱，右侧 `X` 出口门。每舱一个 `!` 触发区 + `G` 闸门 + `S` 实体锚点，全部写在 `containments` 数组里 | `docs/verify/new_dorm_corridor.png`（可见两道铁闸门）；headless 断言 `containment_defs.size() == 5` |
| 靠近收容触发强制开门 + 单次 Boss + 封锁墙 | `breach_trigger.tscn`（Area2D mask=1）检测玩家 → `EventBus.breach_zone_entered` → `GameController._start_breach()`：`Door.force_open()` 无视门禁、生成 Boss、顶部 Boss 血条、广播；`active_breach` 保证同一时间只有一个；击杀 → `breach_cleared` → 闸门升起 + 标记 `breach_<region>_<cid>=cleared` 存档 | headless：触发、门开、Boss 血条事件、闸门开启、第二次触发可用 |
| 设置：音量/灵敏度/按键绑定，各成一项，暂停可调 | 新增 autoload `Settings`（`autoload/settings.gd`，`user://settings.json`）+ `scripts/ui/settings_panel.gd`：主音量 / BGM / 音效三条滑块（走 Master、BGM、SFX 总线，暂停时依然实时生效）、鼠标灵敏度（镜头前探距离）、摇杆灵敏度、触屏开关、按键绑定（逐动作按钮，按下新键即绑定，Esc 取消）、恢复默认。主菜单和暂停菜单都有入口 | `docs/verify/new_settings_panel.png`；headless：音量写入、InputMap 重绑定生效 |
| 手机虚拟摇杆与按键，可调位置 | `scripts/ui/touch_controls.gd`（HUD 内实例化，暂停时自动隐藏，**但背包面板打开时只保留「背包」键**，否则手机上没法关背包）：左下摇杆 + 攻击/交互/背包/丢弃/暂停按钮；设置里「编辑按键位置」进入编辑态（黄色边框 + 「拖动」提示 + 「保存布局」），位置归一化存进 `Settings.touch_layout`，可恢复默认 | `docs/verify/new_touch_controls.png`、`new_touch_editing.png`；headless：背包打开后触控层与「背包」键仍可见、其它键隐藏、点「背包」键能关面板 |
| 新增肉鸽模式 | 把 `Webbear0/Minecraft-Survivors`（Godot 4.7，60 脚本/35 场景）整体并入 `res://rogue/`，autoload 重命名为 `RogueState`/`RogueAudio`（避免与 `GameState`/`AudioManager` 冲突），资源增量合并进 `assets/`（不覆盖已有 SCP 贴图）。主菜单新增「肉鸽模式：我的世界幸存者」；肉鸽主菜单新增「返回《SCP：像素收容》」。进入肉鸽时 `GameState.suspended = true` 挂起收容模式的计时/污染/收容逻辑，**局外钻石/铁匠铺进度只存在于 `RogueState`，不会流入剧情模式** | `docs/verify/new_rogue_menu.png`；headless：`game_world.tscn` 实例化并跑 180 帧无报错，敌人生成正常 |

### 1.3 2026-12-13 收尾（P0 复验 + 肉鸽触屏 + 彩蛋 + 手机手感反馈修复）

| 事项 | 结论 / 落点 | 验收 |
| --- | --- | --- |
| P0-1 关卡推进末段复验 | **通过**。上一轮"卡死"不是游戏 bug，是 `_work/smoke.gd` 自己的问题：① `Entities` 下还有伤害飘字节点，测试把 `get_child(0)` 当 Boss 调 `take_damage` 直接抛错，协程中断后进程永不退出（日志停在 `only one breach at a time`）；② 出口门开门后有 0.22 秒**真实计时器**再切区，原来只等 30 帧（headless 帧比真实时间快）所以误判失败 | `FAILURES=[]`：单次互斥、连清 5 舱、最后闸门开启、出口门切到轻收容区全过 |
| P0-2 肉鸽全流程验收 | **通过**。新增 `_work/rogue_flow.gd`：角色选择（4 张卡）→ 点开始切 `game_world` → 出怪 → 升级三选一（暂停/3 卡/选择后恢复）→ 宝箱收下 → 暂停面板 + 局内设置开关 → 胜利结算（标题/统计/钻石）→ 结算返回肉鸽主菜单 | `_work/rogue_flow.gd` 全绿，`FAILURES=[]`；测试里 `RogueState.save_disabled = true`，不会污染真实存档 |
| P1-3 肉鸽触屏 | **已补**。新增 `rogue/scripts/ui/touch_joystick.gd`（CanvasLayer，挂在 `game_world.tscn` 的 `TouchJoystick` 节点）：左下虚拟摇杆，开关/灵敏度/位置复用 SCP 的 `Settings`（设置 → 触屏 / 编辑按键位置），向量写 `Settings.joystick_vector`；`rogue/scripts/player/player.gd` 读摇杆向量后覆盖键盘输入；暂停/弹窗/关闭触屏时自动隐藏 | `docs/verify/rogue_touch_joystick.png`；headless：摇杆图层出现、开关联动、向量驱动 `velocity.x > 30` |
| 彩蛋 ↑↑↓↓←→←→BA | **已加**。`autoload/game_state.gd` 用 `_input` 记忆按键序列（`KONAMI_CODE`，输错自动回退重判），命中后 `生命上限 ×30 + 回满血 + 玩家伤害 ×10`；再输一次关闭。只作用于剧情模式（`suspended` 的肉鸽模式不响应），不写进存档（`save_game()` 只存 `base_max_hp`），重开/读档恢复普通数值 | `docs/verify/easter_egg.png`（底部提示条 + 满血长条）；headless 断言：激活、上限 ×30、回满、伤害 ×10、存档只存原始上限、输入错误重置、再输一次还原 |

> 彩蛋伤害口径：近战 10 → 100、电击枪 15 → 150（`GameState.damage_multiplier` 在 `player.gd` 近战与 `item_use.gd` 电击处相乘）。

#### 1.3.1 2026-12-13 第二轮：手机摇杆 / 击杀回血 / MC 化 UI

| 反馈 | 根因 | 修法 | 验收 |
| --- | --- | --- | --- |
| 手机端人物"到处乱跑"，摇杆动了就停不下来 | 摇杆只吃 GUI 的**模拟鼠标**事件：① 双指时（摇杆 + 攻击键）模拟鼠标只跟第一根手指，事件会串；② 手指滑出按键矩形后 GUI 收不到 `mouse release`；③ 桌面鼠标 release 分支只清视觉 knob、**没清 `Settings.joystick_vector`**；④ 摇杆灵敏度可到 2.0，向量没限长会让人物超速 | `scripts/ui/touch_controls.gd` 的 `TouchPad` 增加真实触摸路径：按 `InputEventScreenTouch/ScreenDrag` 的**手指 index** 跟踪，`_input` 全局收 press/drag/release（手指滑出范围也能收到松手）；一旦用过触摸就置 `_touch_mode`，屏蔽模拟鼠标路径；release / 隐藏 / 暂停 / 编辑布局时都 `reset_input()` 清零向量并 `Settings.set_joystick_vector(ZERO)`；`player.gd` 对摇杆向量 `.limit_length(1.0)`。肉鸽 `rogue/scripts/ui/touch_joystick.gd` 同款处理 | headless：按下驱动、松手归零、双指不串味（干净工程 `FAILURES=[]`） |
| 每打完一个实体回满血 | 原来只有 Boss 死亡会开闸门，玩家血量不回 | `GameState` 连接 `EventBus.entity_killed`（普通实体）与 `EventBus.breach_cleared`（Boss），`heal_after_kill()`：未满血时 `hp = max_hp` + 提示「威胁解除：生命已回满」；`suspended`（肉鸽模式）时忽略 | headless：`hp=5` 后 emit `entity_killed` → `hp == max_hp` |
| 血条改 MC 样式 | SCP HUD 是自定义长条 | `scripts/ui/hud.gd` 左上状态面板改成 **10 颗 MC 红心**（`assets/textures/ui/heart_full/half/bg.png`），按 `hp/max_hp` 比例显示满/半/空心，旁边小字显示 `当前/上限`（彩蛋 3000 血也能读数），血量 ≤25% 红心变红 | `docs/verify/new_dorm_corridor.png`；headless：10 颗心、半血 5 颗满心 |
| 主界面 UI 照肉鸽（MC 风格） | SCP 主菜单是 Among Us 风格深色面板 | 重写 `scripts/ui/main_menu.gd`：`dirt.png` 放大 4 倍平铺做背景 + 暗角 + LED 图标行 + 描边绿色标题 + MC 九宫格按钮（`btn_normal/hover/disabled.png`）+ 左下版本号 + 底部操作提示；顺带修掉版本号显示成空 `v` 的问题 | `docs/verify/new_main_menu.png` |
| 游戏内其它 UI 也统一 MC 风格 | 之前只换了主菜单和血条，HUD 面板/暂停/死亡/选择/结局/设置仍是青色圆角 Among Us 风 | 新增 `scripts/ui/mc_style.gd`（`class_name McStyle`）：九宫格按钮、硬边像素面板（圆角 0 / 2px 描边 / 无阴影）、描边文字、硬边进度条、4 倍泥土背景。`hud.gd` 的 `_panel_style/_label/_bar` 全部改走 McStyle，暂停菜单改名「游戏菜单」+ 泥土背景，死亡界面改 MC 的「你死了！」红字 + 泥土红罩，终端选择面板改 MC 对话框，结局界面改泥土背景；`settings_panel.gd` 同样 MC 化（泥土背景 + 灰面板 + 金色分组标题）；`inventory_slot.gd` 槽位改硬边 2px 白灰描边、hover 米白；快捷栏槽位改 MC 灰底方角。强调色由青色 `#63E6C4` 换成 MC 金 `#FFEB8C` | `docs/verify/new_pause_menu.png`、`new_death_screen.png`、`new_choice_panel.png`、`new_inventory_slots.png`、`new_settings_panel.png`、`new_dorm_corridor.png` |

---

## 2. 快速开始

1. 用 Godot 4.7.2 或 4.8 打开 `E:\mcgame\SCP-Pixel-Containment`（不是 `E:\mcgame` 根目录）。
2. 按 F5，主菜单点“开始新游戏”（或“肉鸽模式：我的世界幸存者”进入独立的幸存者玩法）。
3. 操作：

| 按键 | 功能 |
| --- | --- |
| W/A/S/D 或方向键 | 八向移动（5 m/s，通风管内 3 m/s）；静止时朝向鼠标，可用鼠标“注视”SCP-173 |
| E | 交互（门、箱子、终端、合成台、地面掉落物） |
| J / 鼠标左键 | 近战 10 伤害，冷却 0.42 秒 |
| 1-9 | 使用物品栏物品（物品栏初始 5 格，逐层扩容到 9 格；门禁卡必须先按数字键使用授权） |
| Tab / I | 打开/关闭背包面板（暂停游戏，MC 式点击拾放） |
| Q | 丢弃物品栏第 1 件（物品栏空时丢背包第 1 件） |
| Esc | 暂停（暂停面板里有「设置」，可实时调音量/按键） |
| R | 死亡界面下重生 |
| ↑↑↓↓←→←→BA | 彩蛋（仅剧情模式）：生命上限 ×30 + 回满血，伤害 ×10；再输入一次关闭 |

> 所有按键都可以在 主菜单 → 设置 → 按键绑定 里改；手机/触屏设备会自动出现虚拟摇杆与按键，位置可在 设置 → 编辑按键位置 里拖动调整。

4. 通关路线（每层都必须从左往右逐个打穿 5 个收容舱，闸门才会打开）：
   D 级宿舍（c1 舱内拿 D 卡 → 用 1 键授权）→ 轻收容区（c2 舱内拿研究员卡、c1 舱内拿多功能工具）→ 重收容区（c4 舱内拿 MTF 卡）→ 地下供能层（c2 舱内修发电机、c5 舱内拿 O5 卡）→ O5 应急室（c5 舱内协议终端选结局）。
5. 导出 EXE：项目 → 导出 → 预置 `SCP: Pixel Containment`（Windows Desktop）→ 导出项目。导出模板需已安装（见 10.1）；本机模板目录 `%APPDATA%\Godot\export_templates\` 下 4.7.2.stable / 4.8.stable 均有 `windows_release_x86_64.exe`，若导出时提示“未找到导出模板”，确认所装引擎版本与模板目录名一致。

---

## 3. 完成度

| 模块 | 状态 |
| --- | --- |
| 工程骨架 / autoload / 数据层 | 完成 |
| 玩家控制 / 近战 / 交互 / 快捷栏 | 完成 |
| 5 区域地图与切换（左→右线性推进，每层 5 个收容舱） | 完成 |
| 14 类实体（173/096/106/049/939/MTF/131/049-2/682/457/966/035/008/999） | 完成 |
| 收容失效 Boss 战（靠近触发 / 强制开门 / 单次封锁 / 闸门） | 完成 |
| 全部 25 件道具效果 + 稀有度合成台 | 完成 |
| 槽位化物品栏 / 背包（放置不前移、交换） | 完成 |
| 收容强度 / 警报 / 污染幻觉 / 广播 | 完成 |
| 三结局 / 存档 / 死亡重生（存档 v3） | 完成 |
| HUD / 主菜单 / 死亡 / 暂停 / 选择 / 结局界面（全部 MC 像素风格） | 完成 |
| 设置系统（音量 / 灵敏度 / 按键绑定 / 恢复默认） | 完成 |
| 手机虚拟摇杆与按键（可拖动布局） | 完成（剧情模式 + 肉鸽模式都有摇杆） |
| 肉鸽模式（Minecraft Survivors 融合） | 完成（全流程 headless 验收通过） |
| 伪 3D 视觉（阴影 / 暗角 / 区域调色 / 相机） | 完成 |
| 彩蛋（↑↑↓↓←→←→BA：生命 ×30 / 伤害 ×10） | 完成（剧情模式） |
| 可破坏方块 / 建造路障 | 未实现 |
| 专属美术（新 SCP 沿用 MC 素材 + 着色） | 部分实现（131 为自绘） |

---

## 4. 架构总览

### 4.1 Autoload（project.godot 中按此顺序）

| 名称 | 文件 | 职责 |
| --- | --- | --- |
| `EventBus` | `autoload/event_bus.gd` | 全局信号总线，系统间唯一通信方式 |
| `GameState` | `autoload/game_state.gd` | 玩家数值、槽位背包、门禁、区域状态、存档 |
| `AudioManager` | `autoload/audio_manager.gd` | 音效加载与 8 通道轮播（Master 总线） |
| `Settings` | `autoload/settings.gd` | 音量（Master/BGM/SFX）、灵敏度、按键绑定、触屏布局，`user://settings.json` |
| `RogueState` | `rogue/scripts/autoload/game_state.gd` | 肉鸽模式局内/局外状态（钻石、角色、武器、波次），`user://save_data.json` |
| `RogueAudio` | `rogue/scripts/autoload/audio_manager.gd` | 肉鸽 BGM 轮播 + SFX；进入模式才接管 Master 音量 |

### 4.2 场景与脚本

```
scenes/
  game/game.tscn            游戏根：Background/RegionHost/CanvasModulate/Entities/Player/Overlay/HUD
  world/region.tscn         区域容器：Floor/Walls/Shadows/Props/Colliders
  player/player.tscn        CharacterBody2D + Sprite + 阴影 + 交互区 + 攻击区 + Camera2D
  props/door.tscn           门（Area2D + 上下两扇 MC 门贴图 + StaticBody 阻挡）
  props/chest.tscn          储物箱
  props/pickup.tscn         地面掉落物（悬浮旋转，靠近按 E 拾取）
  props/terminal.tscn       终端（公告/发电机/协议/蛇之手）
  props/vent.tscn           通风口（仅视觉，速度判定走区域格子）
  props/crafting.tscn       合成台
  enemies/entity.tscn       通用实体基类场景
  enemies/scp_173.tscn, scp_096.tscn, scp_106.tscn, scp_049.tscn,
          scp_939.tscn, mtf.tscn, scp_131.tscn   各实体专属场景
  effects/damage_number.tscn 伤害飘字
  ui/main_menu.tscn        主菜单
  ui/hud.tscn              HUD（代码构建界面）
```

```
scripts/
  game/game.gd             游戏主控：区域加载/实体生成/结局/049 转化
  world/region.gd          ASCII 地图 -> TileMapLayer/碰撞/道具/装饰/墙阴影
  world/door.gd            门：权限检查、材质切换、开门动画、区域切换信号
  world/chest.gd           箱子：随机战利品
  world/pickup.gd          掉落物：悬浮 + 绕竖轴旋转，E 键拾取，自动分类入栏
  world/terminal.gd        终端逻辑
  world/vent.gd            通风口（视觉与 body 进出，速度实际由 game.is_vent_at 判定）
  world/crafting.gd        合成台（3 合金 -> 头盔）
  player/player.gd         玩家控制
  systems/item_use.gd      道具效果分派（静态类 ItemUse）
  enemies/entity.gd        实体基类（生命/受击/击退/眩晕/束缚/默认追击）
  enemies/scp_173.gd       视线冻结 + 瞬移扭脖
  enemies/scp_096.gd       视线触发 + 穿墙追逐
  enemies/scp_106.gd       减速 + 周期拖拽
  enemies/scp_049.gd       接触重伤（转化在 game.gd）
  enemies/scp_939.gd       模仿语音 + 失忆标记
  enemies/mtf.gd           优先打 SCP 的步枪兵
  enemies/scp_131.gd       跟随 + 预警，无攻击
  ui/main_menu.gd          主菜单构建
  ui/hud.gd                HUD/死亡/暂停/选择/结局界面 + 背包面板
  ui/inventory_slot.gd     MC 风格物品槽（图标/数量/点击拾放，class_name InventorySlot）
  effects/shadow_helper.gd 椭圆阴影纹理生成
```

### 4.3 数据（全部运行时读取，改数据不用改代码）

| 文件 | 内容 |
| --- | --- |
| `data/items.json` | 22 件道具：name/grade/type/icon/tint/desc 及效果参数 |
| `data/entities.json` | 9 个实体：hp/grade/threat/behavior/speed/伤害/收容击杀值 |
| `data/regions.json` | 5 个区域：贴图、ambient、ASCII 地图、门、拾取、loot、实体点、终端 |

### 4.4 碰撞层约定

| 层 | 值 | 用途 |
| --- | --- | --- |
| 1 | 1 | 玩家 |
| 2 | 2 | 实体（SCP/MTF） |
| 3 | 4 | 世界阻挡（墙/门 blocker） |
| 4 | 8 | 交互区（门/箱/终端/合成台） |

玩家 `layer=1 mask=4`；实体 `layer=2 mask=4`（096 例外 mask=0 穿墙）；攻击区 `mask=2`；交互区 `mask=8`。

---

## 5. 关键机制

### 5.1 区域构建

`region.build(id, def)` 读取 `regions.json`：

- 字符表：`.` `,` 地板；`#` `=` 墙；`D` 内部门；`X` 跨区门；`C` 箱子；`T` 终端；`V` 通风口；`K` 合成台；`Y` 蛇之手涂鸦；`P` 出生点。
- 地板/墙体分别写入两个 TileMapLayer；墙按行合并为 StaticBody2D 碰撞。
- 墙体下缘生成渐变阴影（`z_index=-9`）制造伪 3D。
- 每区域随机摆放 10 个装饰（书架/木桶/火把，`z_index=-2`）。
- 地图尺寸 36x15 格，`TILE=16`。

### 5.2 输入

动作定义在 `project.godot [input]`，`player.gd` 的 `_ensure_actions()` 会在运行时检查并重建（防编辑器把 `device` 写坏）。动作：move_up/down/left/right、interact(E)、attack(J/左键)、use_1..4、pause(Esc)、inventory(I)、flashlight(F)。

### 5.3 玩家与交互

- `Input.get_vector` → `velocity` → `move_and_slide()`，速度 `SPEED=80`（5 m/s，16 px = 1 m）乘 `GameState.speed_multiplier` 与 106 的 `slow_ratio`。
- 站在 `V` 格时速度切 `VENT_SPEED=48`（3 m/s），由 `GameController.is_vent_at()` 判定。
- 交互：`InteractArea`（半径 16）每帧取 `get_overlapping_areas()` 最近目标，按 E 调 `interact(player)`。
- 近战：`AttackArea` 开启 0.12 秒，命中 `take_damage(10, "melee", aim_dir)`。

### 5.4 实体

`Entity` 基类提供：生命、头顶血条（受伤后显示，`_draw()` 绘制）、闪白、伤害飘字、击退、`stun_entity`、`bind_entity`、默认追击与接触伤害（命中时精灵弹一下作为攻击动作）、死亡扣收容强度并广播。

各子类只重写 `setup()`（调整速度/伤害/碰撞）和 `_behavior(delta)`：

- 173：先判断视线可达（射线 mask 4 无遮挡），玩家朝向与自身方向点积 <0.35 视为“移开视线”。视线中断的第一时间播放音效并广播“SCP-173 正在移动”；累计 0.5 秒后瞬移贴脸，随后有 0.45 秒反应窗 —— 期间把鼠标/视线移回 173 身上可取消扭脖伤害（100），否则结算。遗忘帽期间不造成伤害。注视判定用 `player.aim_dir`，静止时该朝向取鼠标方向，所以玩家可以用鼠标“盯住”它。
- 096：看到脸（点积 >0.45 且无遮挡）后追 60 秒，速度 70，穿墙，接触 100 伤害（0.8 秒冷却 + 攻击弹跳反馈 + 音效）。
- 106：靠近 46 px 内减速 0.55 并每 3 秒 20 伤害、污染 +10。
- 049：接触 25 伤害；被其击杀的玩家 10 秒后原地生成 `scp_049_2`。
- 939：每 8-13 秒播放人类惨叫；150 px 内设置失忆标记（`flags.amnesia_until`，目前未消费）。
- MTF：优先选 320 px 内最近的 SCP，否则玩家持 O5/MTF 卡或距离 <150 时攻击；每 1.2 秒 20 伤害并画弹道线。
- 131：跟随玩家保持距离，每 10 秒若 220 px 内有异常则广播预警。

### 5.5 道具使用

`ItemUse.use(item_id, player) -> {ok, message}`，按 `type` 分派：

`keycard`（授予权限）、`heal`（医疗包 40）、`heal_buff`（止痛药 15 + 30 秒忽略减速）、`cure`（清毒）、`battery`（电击枪 +1）、`taser`（15 伤害 + 眩晕 2 秒，3 发，173 免疫）、`chains`（对非 S 级束缚 3 秒，一次性）、`hat`（遗忘帽隐身 30 秒，冷却 300 秒，污染 +15）、`ring`（玉戒指切换佩戴，免疫认知危害 + 0.5/s 中毒）、`panacea`（SCP-500 满血清负面 + 120 秒免疫）、`summon_potion`（召唤血肉实体，污染 +40）、`helmet`（切换佩戴，免疫认知危害，速度 -10%）、`amnestic`（清地图标记，污染 +20）、`tool/material`（提示用法，不消耗）。

### 5.6 收容与警报

- 每区域 `containment` 初始 100，`kill` 时按实体 `containment_kill` 扣 5-20。
- `<70` 升黄警、`<30` 升红警，`<=0` 区域收容失效（广播 + 生成突破实体）。
- 红警区域每秒 `-0.6` 收容强度（`GameState._tick_breaches`）。
- 每 45-90 秒有 55% 概率随机扣某区域 3-8 点并广播。
- 红警时研究员级门自动锁死；O5 电梯需 `flags.power_on`。

### 5.7 污染与幻觉

污染 0-100，满值触发 `EventBus.hallucination_triggered`，`game.gd` 打开 `hallucination.gdshader` 6 秒（扭曲/色差/扫描线/红色脉冲），随后污染回落到 60。

### 5.8 结局

O5 应急室 `protocol` 终端弹出 `show_choice("应急收容协议", [restart, nuke, cancel])`，回调 `EventBus.ending_triggered.emit("restart"/"nuke")`；蛇之手由 power 区 `Y` 涂鸦触发 `"snake"`。`game._on_ending()` 记录到 `GameState.unlocked_endings`、存档、调 `hud.show_ending()`。结局界面暂停游戏并可返回主菜单。

### 5.9 存档与重生

- 进入区域自动 `GameState.save_game()` 到 `user://save.json`（`custom_user_dir_name="mc_survivors"`，避开中文目录名问题）。
- 死亡：`GameState.kill()` → `player_died` → HUD 显示“收容失效”界面。
- 重生：`GameState.revive()` 回满血、清负面、随机丢弃 1 件物品、回宿舍。

### 5.10 物品栏 / 背包 / 丢弃

- `GameState` 维护两个容器：`inventory`（物品栏，初始 5 格，对应数字键 1-9）与 `backpack`（背包，27 格，9x3）；`inventory_counts` 记录同一 item_id 的数量，一个 item_id 只存在其中一个容器里。
- 物品栏扩容：`enter_depth(region_id)` 按区域深度（dorm 0 / light 1 / heavy 2 / power 3 / o5 4）把容量设为 `HOTBAR_BASE(5) + 已到达最深深度`，上限 `HOTBAR_MAX(9)`。只增不减，进入浅区不会缩；死亡时 `_shrink_hotbar_on_death()` 回到 5 格并把第 6 格起的物品转入背包（背包也满则留在物品栏避免丢失），`max_depth` 归零。
- 自动分类：`items.json` 的 `type` 属于 `keycard/tool/taser/chains/hat/ring/helmet/protocol` 算功能类 → 物品栏；其余（`heal/heal_buff/cure/battery/amnestic/material/summon_potion/panacea`）算道具/合成类 → 背包。首选容器满时自动落到另一个，两边都满则 `add_item` 返回 false（拾取物/箱子不会消失）。
- `move_item(item_id, to_hotbar)` 手动互转；`drop_item(item_id, count)` 移除并 `EventBus.item_dropped`，`GameController.spawn_drop` 在玩家面前（目标格是墙则脚下）生成 `pickup.tscn`。
- 掉落物：悬浮 + 横向压扁/镜像翻转模拟绕竖轴自转；`collision_layer = 8`，加入 `interactable` 组，靠近显示“E 拾取 xxx”，按 E 拾取后按分类自动入栏（背包满则保留在地上）。
- 背包面板（`hud.gd` 的 `_build_inventory_screen`）：**Tab / I** 开关，打开时暂停游戏；MC 风格 46x46 槽位网格（物品栏 5-9 格 + 背包 27 格 9x3），除底部「关闭（Tab / 暂停键）」按钮外没有其它操作按钮。交互是 MC 式：
  - 点击物品格 → 立即从容器取出（原格变空），图标跟随鼠标；
  - 点击物品栏/背包的目标格 → 放下（`GameState.place_item`），目标满则放回原处；
  - 按住从一格拖到另一格松手 = 同上放下（HUD `_input` 用松手时悬停的槽位判断）；
  - 拖到面板外松手 = 整叠丢弃到地上；
  - 关闭面板（Tab）时手上拿着的物品自动放回原容器，不会丢失。
  - **使用物品只能先把物品放进物品栏，再按 1-9**（背包里的物品不能直接使用）。槽位由 `scripts/ui/inventory_slot.gd`（`InventorySlot`，`_gui_input` 处理点击）实现。
- 存档 `SAVE_VERSION = 2`：新增 `backpack`/`hotbar_slots`/`max_depth` 字段；读档时 `version == 1` 的旧档会把原单栏 inventory 按新规则重新拆分入栏。
- 玩家受击反馈：`EventBus.player_damaged` → HUD 全屏红闪（放在 HUD 最底层，不遮血条）+ 血条 0.3 秒平滑下降 + 相机抖动 + 受伤音效，避免“没有反应就突然死”。
- SCP-173 注视：`_is_observed` = 鼠标光标在 173 精灵 34 px 内 **或** `player.aim_dir` 与目标方向点积 ≥ 0.35。静止时 `aim_dir` 取鼠标方向（`player.gd` `_move`），所以鼠标移到 173 身上就等于注视；173 头顶有状态点（绿=被注视，红=正在移动），首次进入视野会 toast 提示。
- 认知危害终端（SCP-012 乐谱室）改为一次性：`terminal.used` 标记，重复交互只提示“不再产生反应”，不能反复刷污染。

---

## 6. 数据格式

### 6.1 regions.json

```json
"dorm": {
  "name": "D级宿舍区", "subtitle": "...",
  "wall_texture": "res://assets/textures/blocks/cobblestone.png",
  "floor_texture": "res://assets/textures/blocks/planks_oak.png",
  "ambient": "#3A4050",
  "map": ["36 个字符的 15 行"],
  "doors": {"18,9": {"to_region": "light", "level": "d", "label": "通往轻收容区", "one_way": false}},
  "items": {"6,2": "card_d"},
  "loot": ["medkit", "battery"],
  "entities": {"scp_173": ["6,4"]},
  "terminals": {"16,8": {"kind": "notice", "label": "...", "text": "...", "contamination": 20}},
  "entry_text": "[Site-19广播] ..."
}
```

终端 `kind`：`notice`、`generator`、`protocol`、`snake`。

### 6.2 items.json

字段：`name/grade/type/icon/tint/desc/stack` + 类型参数（`heal`、`duration`、`durability`、`charges`、`invisible/cooldown`、`poison`、`immunity`、`bind`、`level` 等）。

### 6.3 entities.json

字段：`name/grade/hp/unkillable/threat/behavior/regions/speed/melee/containment_kill` + 特殊参数（`blink_delay/neck_damage`、`chase_time/contact_kill`、`rifle_damage/rifle_interval`、`bite/amnesia`、`convert_time` 等）。`behavior` 目前仅作记录，实际行为由场景脚本决定。

---

## 7. 测试方法

所有测试都在**临时副本**里跑，避免与正在打开的编辑器抢 `.godot` 目录。

```powershell
$tmp = 'C:\Users\Administrator\AppData\Local\Temp\mc_test'
robocopy 'E:\mcgame\SCP-Pixel-Containment' $tmp /E /XD .git .godot
& 'E:\我的文档\桌面\Godot_v4.7.2-stable_win64_console.exe' --headless --path $tmp --import
& 'E:\我的文档\桌面\Godot_v4.7.2-stable_win64_console.exe' --headless --path $tmp --script res://_test.gd
```

冒烟脚本模板（注意两点：`--script` 模式下 autoload 名在编译期不可用，必须 `root.get_node("GameState")`；输出写文件避免管道缓冲）：

```gdscript
extends SceneTree
var GS: Node
var log_file: FileAccess

func _initialize() -> void:
    _run.call_deferred()

func log_line(t: String) -> void:
    log_file.store_line(t)
    log_file.flush()

func _run() -> void:
    log_file = FileAccess.open("res://_log.txt", FileAccess.WRITE)
    await process_frame
    GS = root.get_node("GameState")
    GS.new_game()
    var game: Node = load("res://scenes/game/game.tscn").instantiate()
    root.add_child(game)
    for i in 10:
        await process_frame
    log_line("region=" + str(GS.current_region))
    log_line("done")
    quit()
```

窗口截图验收（不带 `--headless`，运行几秒后保存 PNG）：

```gdscript
func _run() -> void:
    var gs := root.get_node("GameState")
    gs.new_game()
    var game: Node = load("res://scenes/game/game.tscn").instantiate()
    root.add_child(game)
    await create_timer(2.0).timeout
    root.get_viewport().get_texture().get_image().save_png("res://_shot.png")
    quit()
```

已通过的关键验证：5 区域切换、门链 dorm→light→heavy→power→o5、警报 65→黄/20→红、红警研究员门锁死、发电机耐久 100→95、通风口速度切换、合成头盔、电击枪扣电、遗忘帽/SCP-500、协议终端面板、三结局解锁、存档读写、死亡重生、173 隔墙不攻击/进房间背对即死、096 隔墙不触发。

---

## 8. 已知踩坑记录

1. **输入动作 device 被写成 16**：编辑器保存过一次后所有 `InputEventKey` 的 `device` 变成 16，键盘事件匹配不上导致角色不动。已改回 `-1`，并在 `player.gd` 加运行时兜底 `_ensure_actions()`。若再次出现“按键无反应”，先查 `project.godot [input]` 的 `device`。
2. **`--script` 模式编译期找不到 autoload**：测试脚本里直接写 `GameState` 会编译失败，必须 `root.get_node("GameState")`；也不要在测试脚本里写 `child is Door` 这类会预编译含 autoload 脚本的引用，改用 `has_method`。
3. **生成的 .tscn 带 BOM**：PowerShell `Set-Content -Encoding utf8` 写出的文件带 BOM，Godot 报 `Parse Error: Expected '['`。改用 write 工具或 python 以 `utf-8` 无 BOM 写入。
4. **PowerShell 文本替换破坏中文与换行**：`Get-Content -Raw` + `Set-Content` 会把注释变乱码、吞换行。批量文本处理一律写 python 脚本文件再执行。
5. **开门无反应**：`GameController._attach_doors()` 曾被定义但从未调用，门打开后 `entered` 信号没人接，表现为“门消失但场景没变”。现在 `enter_region()` 里会调用。
6. **173/096 隔墙秒杀**：进入新区域时玩家在走廊、实体在房间，实体看不到玩家却触发瞬移/追逐。两者现在都会先做射线遮挡检查（mask 4）。
7. **地图外露灰白**：相机跟随导致看到地图外清屏色。已加 `Background` ColorRect + `Camera2D` limit（地图范围）+ zoom 3.2。
8. **墙与地板同贴图**：light/heavy/o5 曾墙地同材质，视觉混乱。现在地板改 cobblestone / cobblestone_mossy。
9. **中文项目名无法创建 user:// 目录**：已设 `config/use_custom_user_dir=true` + `custom_user_dir_name="mc_survivors"`。
10. **旧 MVP 文件**：`game_world.tscn/gd`、`zombie.tscn/gd`、`slash.tscn/gd`、`grass_tileset.tres` 已删除；`damage_number` 保留（正式版在用）。
11. **道具图标非专属**：部分道具（医疗包=apple、电池=redstone_dust、O5 卡=emerald 着色等）复用 MC 图标，可后续替换。
12. **新贴图必须重新导入**：新增 `assets/textures/entities/scp131_sheet.png` 后若运行时提示资源为空，执行 `--headless --path <项目> --import` 生成 `.import` 与 `.godot/imported` 缓存。
13. **`project.godot [input]` 的 device 再次被写成 16**：本次已全部改回 `-1`（含鼠标事件）。`player._ensure_actions()` 仍会在运行时兜底重建动作，但 `hud.gd` 的 I/Esc/Q 等依赖 InputMap，若按键无反应先查这里。
14. **Python 批量改文本要用 `newline=''`**：`open(...,'w')` 会把 LF 改成 CRLF；项目脚本统一 LF，改完可用脚本检查是否引入 `\r\n`。

---

## 9. 待办与改进建议

1. **方块破坏与建造**：设定里“破坏方块 -1 收容强度”和路障未实现；目前收容强度只由击杀与随机事件驱动。
2. **专属美术**：实体目前复用 MC 实体贴图 + `modulate` 着色（173=僵尸灰、096=骷髅白、106=末影人紫、049=女巫暗、939=洞穴蜘蛛红、MTF=铁骷髅暗、049-2=僵尸绿；131 已改为专属 `scp131_sheet.png` 眼荚贴图）。
3. **UI 字体**：仍是 Godot 默认字体，非像素字体。
4. **平衡**：096 触发后若玩家死亡，`_activated` 不会在新区域重置（换场景会重建实体，暂不影响）；电击枪只对 173 免疫，其余 SCP 均可被眩晕，可再细化。
5. **失忆/认知危害**：939 的 `amnesia_until` 与 049 的“倒地 10 秒”只是标记，没有真正影响操作。
6. **回程门**：轻收容区没有回宿舍的门，目前是单向推进；如需自由往返要在 `light` 的 doors/地图里补 `X`。
7. **显示门禁等级**：门只靠木门/铁门区分，未在门上加锁图标；可在 `Door` 上加等级色小灯。
8. **主菜单“继续游戏”**：存档版本升级需迁移逻辑时注意 `SAVE_VERSION`（当前 v2，v1 旧档自动拆分到物品栏/背包）。
9. **背包格子数量**：物品栏 5→9 格（按区域深度扩容）、背包 27 格（9x3），暂不支持分页/额外扩容；材料堆叠只显示总数量，不按 `stack` 拆格。
10. **死亡惩罚**：`revive()` 仍随机丢失一整叠物品，与新的双栏背包联动，可考虑改为只掉 1 件。

---

## 10. 关键数值速查

| 项 | 值 |
| --- | --- |
| 玩家生命 / 近战 | 100 / 10 |
| 移动速度 / 爬管 | 80 px/s / 48 px/s（16 px = 1 m） |
| 攻击冷却 | 0.42 秒（判定 0.12 秒） |
| 交互半径 | 16 px |
| 区域收容强度 | 100；击杀 -5~-20；黄警 <70；红警 <30；归零失效 |
| 随机突破 | 每 45-90 秒，55% 概率 -3~-8 |
| 污染上限 | 100；满值幻觉 6 秒后回落到 60 |
| 173 | 扭脖 100，视线中断 0.5 秒，贴脸后 0.45 秒反应窗 |
| 096 | 追逐 60 秒，速度 70，接触 100 |
| 106 | 46 px 内减速 0.55，每 3 秒 20 伤害 |
| 049 | 接触 25，击杀后 10 秒转化 049-2 |
| 939 | 咬 30，气雾失忆 20 秒 |
| MTF | 每 1.2 秒 20 伤害，射程 320 |
| 131 | 每 10 秒预警，无攻击 |
| 物品栏 / 背包 | 物品栏 5 格起（每下潜一层 +1，最多 9 格）/ 背包 27 格（9x3）；功能类进物品栏，道具/合成类进背包 |
| 173 注视 | 鼠标光标距 173 ≤ 34 px 或 `aim_dir` 点积 ≥ 0.35 |

---

## 11. 导出与打包

- 导出模板目录：`%APPDATA%\Godot\export_templates\<引擎版本>\`。本机已装 `4.7.2.stable` 与 `4.8.stable`，都含 `windows_debug_x86_64.exe` / `windows_release_x86_64.exe`。
- 导出预置：`SCP: Pixel Containment`（Windows Desktop），选项：console wrapper=No、内嵌 PCK、x86_64。
- 图形界面：项目 → 导出 → 选预置 → 「导出项目」。
- 命令行（无界面）：
  ```
  Godot_v4.8-stable_win64_console.exe --headless --path <项目> --export-release "SCP: Pixel Containment" <输出.exe>
  ```
  `--export-debug` 用 debug 模板；`--export-release` 用 release 模板。
- 报错「在预置路径处未找到导出模板」：说明当前引擎版本的模板目录缺失或版本号不匹配（例如用 4.8 引擎却只有 4.7.2 模板）。去 编辑器 → 项目 → 导出 → 「管理导出模板」下载，或把对应版本的 `.tpz` 解压到模板目录。
- 用 4.8 打开本项目会提示升级；仅编辑/导出无需升级，项目仍保持 `config_version=5` 与 4.7 特性。

---

## 12. 2026-12-13 大改版：数据结构与扩展点

### 12.1 关卡数据（`data/regions.json`）

地图 56x17（dorm/light/heavy/power/o5 同一套骨架，`_work/gen_regions.py` 生成）：

```
行 0/1/15/16 与列 0/55 为墙；走廊在 y=7..9
5 个收容舱：奇数号在下方(y=11..14)，偶数号在上方(y=2..5)
每个舱：左侧 x = CS[i]，宽度 7，门在 (CS[i]+3, 6 或 10)，走廊一侧的触发区在 (CS[i]+3, 8)
闸门：x = CS[i]+7（即舱右边界后一格），挡满走廊三格高
出口门 X 在 (54, 8)
```

新增字段：

```json
"containments": [
  {
    "id": "c1",
    "name": "SCP-173 雕像",
    "entity": "scp_173",
    "hp": 220, "speed": 96, "melee": 26,
    "behavior": "dash",
    "drop": "alloy_ingot",
    "trigger": [6, 8],   // 玩家靠近此格 -> 收容失效
    "gate":    [10, 8],  // 击杀前封锁走廊
    "anchor":  [6, 4],   // Boss 生成点（舱内）
    "door":    [6, 6]    // 需要强制打开的门
  }
]
```

`behavior` 取值：`chase / dash / rage / corrode / plague / lure / regen / burn / stealth / possess / swarm`，全部由 `scripts/enemies/entity.gd` 的 `_boss_behavior()` 实现（无需为每个 SCP 写独立脚本）。

流程标志（存在 `GameState.flags`，随存档持久化）：

- `breach_active: bool` —— 当前是否有未解决的收容失效（同时只允许一个）
- `breach_<region>_<containmentId>: "active" | "cleared"`
- 重新进入区域时 `GameController._restore_containment_states()` 按 these 标志决定闸门开/关。

### 12.2 新增脚本

| 脚本 | 作用 |
| --- | --- |
| `scripts/world/breach_trigger.gd` + `scenes/world/breach_trigger.tscn` | 收容舱触发区（Area2D，mask=1 只测玩家），一次性触发 `EventBus.breach_zone_entered` |
| `scripts/world/seal_gate.gd` + `scenes/world/seal_gate.tscn` | 封锁闸门（3 格高铁门 + 16x48 碰撞），`open_gate()/close_gate()`，开时上移淡出并禁用碰撞 |
| `autoload/settings.gd` | 全局设置：音量总线、灵敏度、按键绑定（InputMap 重建）、触屏布局，`user://settings.json` |
| `scripts/ui/settings_panel.gd` | 设置面板（纯代码构建），主菜单与暂停菜单共用；音量滑块在暂停时仍实时生效 |
| `scripts/ui/touch_controls.gd` | 虚拟摇杆 + 5 个按键，编辑态可拖动并保存布局；摇杆向量写进 `Settings.joystick_vector`，由 `player.gd` 读取 |

### 12.3 EventBus 新增信号

```gdscript
signal breach_zone_entered(region_id: String, containment: Dictionary)
signal breach_started(region_id: String, containment_id: String, display_name: String, max_hp: float)
signal breach_hp_changed(region_id: String, containment_id: String, hp: float, max_hp: float)
signal breach_cleared(region_id: String, containment_id: String, display_name: String)
signal gate_state_changed(region_id: String, containment_id: String, open: bool)
```

### 12.4 背包（存档 v3）

- `GameState.hotbar: Array[String]`（长度 = `hotbar_slots`，5~9，空格为 `""`）
- `GameState.backpack: Array[String]`（固定 27 格）
- `inventory_counts: Dictionary`（item_id -> 数量，同一件物品只占一格）
- 关键 API：`hotbar_item(i)` / `backpack_item(i)` / `slot_item(in_hotbar, i)` / `slot_find_empty(in_hotbar)` / `place_item(item, count, in_hotbar, index)` / `exchange_slot(...)->{ok, displaced, displaced_count}` / `move_item(item, to_hotbar)`
- **不要**再假设容器是紧凑数组；任何新代码取物品请用 `hotbar_item/backpack_item`。
- 读档兼容：v1/v2 的紧凑数组会通过 `_restore_item()` 按分类重排进固定槽位。

### 12.5 物品稀有度与合成（`data/items.json` + `scripts/world/crafting.gd`）

| 稀有度 | 材料 id | 贴图 | 用途 |
| --- | --- | --- | --- |
| C | `scrap_iron` 回收铁锭 | `items/iron_ingot.png` | 3 个 → 医疗包 |
| B | `alloy_ingot` 收容合金锭 | `items/gold_ingot.png` | 3 个 → SCP-148 合金 |
| A | `scp148_alloy` 心灵遮断合金 | `items/diamond.png` | 3 个 → 心灵遮断头盔 |
| S | `netherite_alloy` 下界合金残片 | `items/netherite_ingot.png` | 3 个 → 下界合金遮断头盔（减伤 25%、速度 +10%） |

合成台按 E 弹出 `hud.show_choice()` 配方菜单，材料不足会提示；产物放不下时不会消耗材料。

### 12.6 肉鸽模式融合（`res://rogue/`）

- 来源：`https://github.com/Webbear0/Minecraft-Survivors.git`（已 clone 到 `E:\mcgame\_survivors_src` 备查）。
- 目录：`rogue/scenes/**`、`rogue/scripts/**`（95 个 .gd/.tscn），资源增量合并进 `assets/`（`audio/bgm/*.ogg`、`entities/armor_*_sheet.png`、`creeper_charged_sheet.png`、`items/starfall_mace.png` 等）。
- 机械替换：`res://scripts|scenes/` → `res://rogue/scripts|scenes/`；`GameState` → `RogueState`；`AudioManager` → `RogueAudio`。
- **隔离约定**：
  - 进入肉鸽：主菜单 `_on_rogue()` → `GameState.suspended = true` + `RogueAudio.activate()` + 切到 `res://rogue/scenes/ui/main_menu.tscn`。
  - 返回收容：肉鸽主菜单「返回《SCP：像素收容》」→ `RogueAudio.deactivate()` → `res://scenes/ui/main_menu.tscn`（SCP 主菜单 `_ready` 里 `GameState.suspended = false` 并 `Settings.apply_audio()`）。
  - 肉鸽存档独立：`user://save_data.json`；SCP 存档：`user://save.json`；设置：`user://settings.json`。
  - 肉鸽的钻石/铁匠铺/解锁数据只在 `RogueState`，剧情模式完全不读取。
- 修改肉鸽代码时注意：不要重新引入裸 `GameState`/`AudioManager`，否则会污染 SCP 剧情模式。
- 肉鸽触屏：`rogue/scripts/ui/touch_joystick.gd` 挂在 `game_world.tscn` 的 `TouchJoystick` 节点，与 SCP 共用 `Settings` 的触屏开关 / 摇杆灵敏度 / `touch_layout` 位置；摇杆向量也写进 `Settings.joystick_vector`，由 `rogue/scripts/player/player.gd` 覆盖键盘输入。
- 两套 MC 风格工具并存：肉鸽的 `rogue/scripts/ui/mc_ui_helper.gd`（`class_name McUiHelper`，点击音走 `RogueAudio`）和 SCP 的 `scripts/ui/mc_style.gd`（`class_name McStyle`，不发音，点击音由调用方用 `AudioManager`）。改 SCP 界面优先用 `McStyle`，别把 `McUiHelper` 引进来（会把点击音绑到肉鸽音频）。

### 12.7 本轮踩坑

1. 新增 `.tscn` 时忘记给根节点 `script = ExtResource("1_xxx")`，`instantiate()` 得到裸 `Area2D`，`setup()` 报 “Nonexistent function”。新建场景务必检查这一行。
2. 在 `body_entered` 回调里 `add_child` 会报 “Can't change this state while flushing queries”，要用 `call_deferred()`（`_start_breach.call_deferred()`）。
3. `--script` 模式下 autoload 在编译期不可见（`Identifier not found: Settings`），测试脚本里用 `root.get_node("Settings")`。
4. PowerShell 5.1 运行含中文路径的 ps1 会乱码，需把脚本存成 UTF-8 with BOM，或改用不含中文的路径常量。
5. Python 脚本操作项目文件务必 `encoding='utf-8', newline=''`（保持 LF、无 BOM），否则 Godot 报 `Expected '['`。
6. 背包槽位化后，`GameState.inventory` / `.backpack` 的旧写法（`inventory[0]`、`inventory.has()`）会静默取到空串，改代码时全局 grep `GameState.inventory`。
7. **测试脚本别把 `Entities` 的第一个子节点当 Boss**：实体受伤会把伤害飘字挂到 `Entities` 下，`get_child(0)` 可能是 `damage_number`。用 `has_method("take_damage") and get("is_boss") == true` 过滤（`smoke.gd` 的 `boss_nodes()`）。
8. **headless 的帧数 ≠ 真实时间**：`create_timer(0.22)` 这类真实计时器，只 `await 30 process_frame` 可能还没触发。等待"状态变化"时用 `Time.get_ticks_msec()` 轮询循环。

### 12.8 回归测试脚本

- `E:\mcgame\_work\smoke.gd`：背包槽位/交换/读档、区域切换、合成、Boss 触发→击杀→闸门→连清 5 舱→出口门切区、设置系统、主菜单与肉鸽主菜单实例化、彩蛋（激活/属性/存档/关闭）。
- `E:\mcgame\_work\rogue_flow.gd`：肉鸽全流程（角色选择→开始→出怪→升级三选一→宝箱→暂停/设置→结算→返回主菜单），含触屏摇杆断言。
- `E:\mcgame\_work\rogue_smoke.gd`：肉鸽 `game_world.tscn` 跑 180 帧、敌人生成（快速冒烟）。
- `E:\mcgame\_work\shots.gd`：生成 `docs/verify/new_*.png` 截图（另有 `easter_egg.png`、`rogue_touch_joystick.png`）。
- 运行器：`_work/run_smoke.ps1`、`run_rogue.ps1`、`run_shots.ps1`（robocopy 到临时目录 → `--import` → `--script`）。`rogue_flow.gd` 可复用 run_smoke 的方式：把脚本拷成临时工程的 `_test.gd` 再 `--script res://_test.gd`。

### 12.9 彩蛋实现（扩展点）

- 序列常量 `GameState.KONAMI_CODE`、倍率 `KONAMI_HP_MULT` / `KONAMI_DAMAGE_MULT`；检测在 `GameState._input()`（autoload `process_mode = ALWAYS`，暂停时也能输入；`suspended` 为真即肉鸽模式时直接忽略）。
- `GameState.base_max_hp` 是不叠倍率的原始上限，`save_game()` 只存它；`max_hp` 是生效值。读档后按 `konami_active` 重新计算。
- 玩家伤害统一走 `GameState.damage_multiplier`：近战（`player.gd` 的 `_on_attack_body_entered`）与电击枪（`item_use.gd` 的 `_use_taser`）。新增伤害来源时记得乘这个倍率。

