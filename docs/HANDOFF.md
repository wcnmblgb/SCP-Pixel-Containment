# SCP：像素收容 — 接手文档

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
- **MC 风格背包面板**：Tab/I 打开（暂停），46x46 槽位网格，**无任何按钮**；点击物品立即拿起（原格清空、图标跟鼠标）→ 点击目标格放下；按住拖到目标格松手同样生效；拖出面板外松手丢弃；关闭面板自动把手上物品放回。
- **使用限制**：物品必须放进物品栏后按 1-9 使用，背包内不能直接“用”。
- **丢弃与拾取**：Q 键丢物品栏第 1 件（或面板拖出丢弃）；掉落物在地上悬浮 + 绕竖轴自转，靠近显示「E 拾取 xxx」，捡起后按分类自动入栏。
- **死亡重置扩容**：重生时物品栏回到 5 格，第 6 格起的物品转入背包（背包满则留在物品栏避免丢失），本轮扩容进度清零。

**验证记录**：headless 回归覆盖扩容 5→6→7→8→9 / 回浅区不缩 / 死亡收缩并转背包 / 点击拾起放下取消 / 012 只加一次污染 / 173 朝向判定；窗口截图在 `docs/verify/`（`inventory_panel.png`、`inventory_pickup.png`、`hotbar_expand.png`、`scp131_eye_pod.png`、`drop_pickup.png`、`hit_feedback.png`、`entity_hpbar.png`）。

---

## 2. 快速开始

1. 用 Godot 4.7.2 或 4.8 打开 `E:\mcgame\SCP-Pixel-Containment`（不是 `E:\mcgame` 根目录）。
2. 按 F5，主菜单点“开始新游戏”。
3. 操作：

| 按键 | 功能 |
| --- | --- |
| W/A/S/D 或方向键 | 八向移动（5 m/s，通风管内 3 m/s）；静止时朝向鼠标，可用鼠标“注视”SCP-173 |
| E | 交互（门、箱子、终端、合成台、地面掉落物） |
| J / 鼠标左键 | 近战 10 伤害，冷却 0.42 秒 |
| 1-9 | 使用物品栏物品（物品栏初始 5 格，逐层扩容到 9 格；门禁卡必须先按数字键使用授权） |
| Tab / I | 打开/关闭背包面板（暂停游戏，MC 式点击拾放） |
| Q | 丢弃物品栏第 1 件（物品栏空时丢背包第 1 件） |
| Esc | 暂停 |
| R | 死亡界面下重生 |

4. 通关路线：宿舍拾取 D 卡（左上角固定刷新）→ 按 1 使用 → 中央下方木门按 E → 轻收容区取研究员卡 → 重收容区取 MTF 卡 → 地下层修发电机并拿 O5 卡 → O5 应急室终端选择结局。
5. 导出 EXE：项目 → 导出 → 预置 `SCP: Pixel Containment`（Windows Desktop）→ 导出项目。导出模板需已安装（见 10.1）；本机模板目录 `%APPDATA%\Godot\export_templates\` 下 4.7.2.stable / 4.8.stable 均有 `windows_release_x86_64.exe`，若导出时提示“未找到导出模板”，确认所装引擎版本与模板目录名一致。

---

## 3. 完成度

| 模块 | 状态 |
| --- | --- |
| 工程骨架 / autoload / 数据层 | 完成 |
| 玩家控制 / 近战 / 交互 / 快捷栏 | 完成 |
| 5 区域地图与切换 | 完成 |
| 8 类实体（173/096/106/049/939/MTF/131/049-2） | 完成 |
| 全部 22 件道具效果 | 完成 |
| 收容强度 / 警报 / 污染幻觉 / 广播 | 完成 |
| 三结局 / 存档 / 死亡重生 | 完成 |
| HUD / 主菜单 / 死亡 / 暂停 / 选择 / 结局界面 | 完成 |
| 伪 3D 视觉（阴影 / 暗角 / 区域调色 / 相机） | 完成 |
| 背包面板（Tab）/ 物品栏与背包自动分类 / 拖拽 | 完成 |
| 物品丢弃 / 地面掉落物（悬浮旋转，E 拾取） | 完成 |
| 可破坏方块 / 建造路障 | 未实现 |
| 专属美术（实体、道具、UI 字体） | 未实现，复用 MC 素材与默认字体 |

---

## 4. 架构总览

### 4.1 Autoload（project.godot 中按此顺序）

| 名称 | 文件 | 职责 |
| --- | --- | --- |
| `EventBus` | `autoload/event_bus.gd` | 全局信号总线，系统间唯一通信方式 |
| `GameState` | `autoload/game_state.gd` | 玩家数值、背包、门禁、区域状态、存档 |
| `AudioManager` | `autoload/audio_manager.gd` | 音效加载与 8 通道轮播 |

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
- 背包面板（`hud.gd` 的 `_build_inventory_screen`）：**Tab / I** 开关，打开时暂停游戏；MC 风格 46x46 槽位网格（物品栏 5-9 格 + 背包 27 格 9x3），**没有任何操作按钮**。交互是 MC 式：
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
