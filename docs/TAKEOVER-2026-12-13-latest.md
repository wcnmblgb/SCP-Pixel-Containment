# 接手文档 · SCP：像素收容（2026-12-13 最新）

> 本文是**最新**的接手入口，取代 `TAKEOVER-2026-12-13.md`。
> 设计/架构/数值表看 `HANDOFF.md`（535+ 行，§9 §10 是数值，§12 是扩展点）。
> 三份文档冲突时，**以本文为准**。

---

## 1. 一句话现状

10 项原始需求全部完成并验收；在 12-13 做了两轮收尾：**P0 两项补验通过、肉鸽触屏补齐、加了 Konami 彩蛋、修了手机摇杆"一直走"、击杀回血、整块 UI 改成 Minecraft 像素风格**。代码已提交（`b94cd4f`），`ver/1.2/` 下的 APK 与 EXE 已重新导出、APK 使用自建发布密钥签名。

> **12-13 追加修复（本轮）**：手机端点开背包后关不掉 —— 背包一打开就暂停游戏，而触控层在暂停时整层隐藏，虚拟「背包」键随之消失。已修：暂停时只保留「背包」键（点它关面板）+ 面板底部加「关闭」按钮 + 暂停键在背包开着时也用来关背包。SCP smoke / 肉鸽全流程回归 `FAILURES=[]`，截图 `docs/verify/new_inventory_slots.png`。提交 `faf4dc1`，`ver/1.2/` 的 APK（versionCode 4）与 EXE 已重新导出。

---

## 2. 五分钟跑起来

| 事项 | 值 |
| --- | --- |
| 项目根 | `E:\mcgame\SCP-Pixel-Containment`（**不是** `E:\mcgame`） |
| 引擎 | `E:\我的文档\桌面\Godot_v4.8-stable_win64_console.exe`（工程按 4.7 特性集写，4.8 打开正常） |
| 运行 | 打开工程按 F5；主场景 `scenes/ui/main_menu.tscn` |
| 已有产物 | `E:\mcgame\ver\1.2\SCP-Pixel-Containment.apk`（108 MB）、`...\SCP-Pixel-Containment.exe`（144 MB） |
| 当前版本号 | 界面显示 `v1.0`（`project.godot` 没有 `application/config/version`，`main_menu.gd` 兜底填 1.0；要改版本就加这个设置） |

目录速览：`autoload/`（EventBus、GameState、AudioManager、Settings、RogueState、RogueAudio）、`scenes/`、`scripts/`、`data/`（items / entities / regions JSON）、`rogue/`（肉鸽模式整包）、`docs/`、`assets/`、`tools/`、`_work/` 不在项目内。

---

## 3. 提交与工作区

```
faf4dc1  fix(ui/touch): 手机端点开背包后关不掉（暂停时保留背包键 + 面板关闭按钮）
acd8627  docs: 新增最新接手文档 TAKEOVER-2026-12-13-latest
b94cd4f  fix(ui/手感): 摇杆松开归零 + 击杀回满血 + 全 UI 改 MC 像素风格
daafff1  docs: 记录 29f96c6 提交号
29f96c6  overhaul 2026-12-13: 10 项需求 + P0 复验 + 肉鸽触屏 + Konami 彩蛋
8dcad30  baseline: 2026-12-13 before overhaul
```

- 工作区干净；`export_presets.cfg`、`docs/`、`rogue/` 全部已跟踪。
- 回滚点：`8dcad30` 是大改版前的干净基线。
- **注意**：`export_presets.cfg` 不存密码（Godot 4.3+ 签名在编辑器设置里）。

---

## 4. 需求完成表

| # | 需求 | 状态 | 落点 / 验收 |
| --- | --- | --- | --- |
| 1 | 净化水贴图 | 完成 | `assets/textures/items/water.png` + `items.json` 图标 |
| 2 | 背包/快捷栏槽位化，扩容不前移 | 完成 | `GameState.hotbar/backpack` 定长数组、`place_item(index)`、`exchange_slot`；smoke 断言 11 条 |
| 3 | 合成台稀有度四档 | 完成 | `scripts/world/crafting.gd` + `items.json` 的 `tier` |
| 4 | 每层从左走到右、5 个 SCP、Boss 战 | 完成 | `data/regions.json`（`_work/gen_regions.py` 生成，不要手改）；5 区域 × 5 收容舱 |
| 5 | 靠近收容舱触发失效 + 强制开门 + 单次互斥 | 完成 | `breach_trigger.tscn` → `GameController._start_breach()` → `Door.force_open()` |
| 6 | 踢掉 Among Us 画风，全部 MC 像素风 | 完成 | 三套替换：实体贴图、UI（`scripts/ui/mc_style.gd`）、主菜单 |
| 7 | 收容舱清空后开闸门 | 完成 | `breach_cleared` → `seal_gate.open()`；出口门再切区 |
| 8 | 设置：音量/灵敏度/按键，各成一项，暂停可调 | 完成 | `autoload/settings.gd` + `scripts/ui/settings_panel.gd`，`user://settings.json` |
| 9 | 手机虚拟摇杆与按键，可调位置 | 完成（含肉鸽） | SCP：`scripts/ui/touch_controls.gd`；肉鸽：`rogue/scripts/ui/touch_joystick.gd`；布局存 `Settings.touch_layout` |
| 10 | 新增肉鸽模式 | 完成（全流程验收） | `rogue/`，autoload 改名 `RogueState`/`RogueAudio`，进肉鸽时 `GameState.suspended = true` |
| 附 | 彩蛋 ↑↑↓↓←→←→BA | 完成 | 生命上限 ×30 + 回满 + 伤害 ×10，再输一次关闭；不写存档 |
| 附 | 击杀回满血 | 完成 | `GameState.heal_after_kill()`（普通实体 + Boss 都生效） |

---

## 5. 当前规则（容易被问到的）

### 5.1 彩蛋

- 在剧情模式任意时刻（含暂停）依次按 `↑ ↑ ↓ ↓ ← → ← → B A`。
- 效果：`max_hp = 100 × 30 = 3000` 并回满；玩家造成伤害 ×10（近战 10→100、电击枪 15→150）。
- 再输一次同样序列关闭，数值还原为当前 `base_max_hp`。
- 只作用于 SCP 剧情模式（`GameState.suspended` 的肉鸽模式不响应），**不写进存档**：`save_game()` 只存 `base_max_hp`。
- 实现：`autoload/game_state.gd` 的 `_input()` / `_toggle_konami()`；序列常量 `KONAMI_CODE`；伤害倍率 `damage_multiplier`。

### 5.2 击杀回血

- 击杀任意普通实体（`EventBus.entity_killed`）或收容舱 Boss（`EventBus.breach_cleared`）后，只要不是满血就回满并提示「威胁解除：生命已回满」。
- 实现：`GameState.heal_after_kill()`，两条信号都在 `_ready()` 里连。

### 5.3 手机触屏

- 摇杆吃**真实触摸事件**（`InputEventScreenTouch/ScreenDrag`，按手指 index 跟踪），不是 GUI 模拟鼠标：
  - 松手（哪怕手指已滑出圆圈）、暂停、死亡、隐藏触控层、进入布局编辑 → 一律清零 `Settings.joystick_vector`；
  - 一旦用过触摸就 `_touch_mode = true`，屏蔽模拟鼠标路径（防双指串味）；
  - 摇杆向量 `.limit_length(1.0)`，灵敏度调到 2.0 也不会超速。
- 按钮（攻击/交互/背包/丢弃/暂停）走 `action_pressed` → `Input.action_press` 90ms 后释放。
- **背包开关**：背包面板打开会把游戏暂停，触控层此前在暂停时整层隐藏 → 「背包」键跟着消失，手机上打开了就关不掉。现在：
  - 暂停时只保留「背包」这一个虚拟键（其余键隐藏并忽略动作），点它就是关背包；
  - 面板底部另有一个「关闭（Tab / 暂停键）」按钮；
  - 暂停键（Esc / 虚拟暂停键）在背包开着时也用来关背包，不再无反应；
  - 开关通过 `EventBus.inventory_toggled(open)` 通知 `touch_controls.gd`。
- 布局：设置 → 触屏 → 「编辑按键位置」，拖到位置后「保存布局」；位置归一化存 `Settings.touch_layout`。

### 5.4 UI 风格

- 统一 MC 像素风，工具是 `scripts/ui/mc_style.gd`（`class_name McStyle`）：
  - `McStyle.button()` 九宫格按钮（`btn_normal/hover/disabled.png`）
  - `McStyle.panel()` 硬边面板（圆角 0、2px 边框、无阴影）
  - `McStyle.label()` 带黑描边文字
  - `McStyle.bar()` 硬边进度条
  - `McStyle.dirt_background()` 泥土 16×16 放大 4 倍平铺 + 压暗
- HUD 血条 = **10 颗 MC 红心**（`heart_full/half/bg.png`）+ `当前/上限` 小字；血量 ≤25% 红心变红。
- 强调色是 MC 金 `#FFEB8C`（原来是青色 `#63E6C4`）。
- 肉鸽有自己的一套 `rogue/scripts/ui/mc_ui_helper.gd`（`class_name McUiHelper`，点击音绑 `RogueAudio`）。**改 SCP 界面用 `McStyle`，别把 `McUiHelper` 引进来。**

---

## 6. 验证手段（改完必跑）

所有脚本在 `E:\mcgame\_work\`（不在项目内，不受 git 管理）：

| 脚本 | 覆盖 | 运行器 |
| --- | --- | --- |
| `smoke.gd` | 槽位/扩容/存读档、五区域穿越、合成、Boss 战 5 舱全清、出口切区、设置、主菜单、触屏摇杆（按下/松手/双指）、**手机端背包开关（暂停时背包键可见/点按与关闭按钮都能关）**、击杀回血、MC 红心、彩蛋全套 | `run_smoke.ps1` |
| `rogue_flow.gd` | 角色选择→开始→出怪→升级三选一→宝箱→暂停/设置→胜利结算→返回主菜单，含肉鸽摇杆 | 同上（脚本换成 `rogue_flow.gd`） |
| `rogue_smoke.gd` | 肉鸽 `game_world.tscn` 跑 180 帧、出怪 | `run_rogue.ps1` |
| `shots.gd` | 生成 `docs/verify/*.png`（含暂停/死亡/选择面板） | `run_shots.ps1` |

通过标准：日志里 `FAILURES=[]` 且 stderr 无 `SCRIPT ERROR`。

**最近一次全量结果（12-13 11:0x，干净工程）**：SCP smoke `FAILURES=[]`、肉鸽全流程 `FAILURES=[]`。

验收截图在 `docs/verify/`（20 张 PNG），本轮新增：
`new_main_menu.png`、`new_dorm_corridor.png`、`new_pause_menu.png`、`new_death_screen.png`、`new_choice_panel.png`、`new_inventory_slots.png`、`new_settings_panel.png`、`easter_egg.png`、`rogue_touch_joystick.png`。

---

## 7. 打包与签名（12-13 已打通）

### 7.1 环境（本机已就绪）

- Godot 4.8 导出模板：`%APPDATA%\Godot\export_templates\4.8.stable`（含 `android_debug.apk` / `android_release.apk`）
- JDK：`C:\Program Files\Eclipse Adoptium\jdk-17.0.20.101-hotspot`
- Android SDK：`%APPDATA%\Godot\android-sdk`（build-tools 35/36、platform android-36、cmdline-tools），Godot 编辑器设置里已指向它

### 7.2 发布密钥（**必须长期保存**）

> 开源仓库**不记录**发布密钥的密码、别名、指纹和本机路径；这些只保存在本机 Godot 编辑器设置 / 私有笔记里。

| 项 | 值 |
| --- | --- |
| 文件 | `%APPDATA%\Godot\keystores\<release>.keystore`（仅本机保存，**绝不提交 git**） |
| 类型 | PKCS12 |
| Alias | 见私有记录 |
| 库密码 / 密钥密码 | 见私有记录（不要把密码写进仓库） |
| 有效期 | 10000 天 |

> 以后更新 APK 必须用同一签名，否则手机装不上（只能先卸载，`user://` 存档会丢）。keystore 别提交 git，也不要把整目录打包上传（`.godot/export_credentials.cfg` 里也存有签名配置）。

Godot 4.3+ 的签名配置**不在 `export_presets.cfg`**，在「编辑器 → 编辑器设置 → 导出 → Android」三栏：
发布密钥库 / 发布密钥库用户名（alias）/ 发布密钥库密码（存于 `%APPDATA%\Godot\editor_settings-4.8.tres`）。

### 7.3 导出

编辑器：项目 → 导出 → Android → 导出项目（预设里的输出路径是 `../ver/1.2/SCP-Pixel-Containment.apk`）。

命令行：

```powershell
& 'E:\我的文档\桌面\Godot_v4.8-stable_win64_console.exe' --headless `
  --path 'E:\mcgame\SCP-Pixel-Containment' `
  --export-release 'Android' 'E:\mcgame\ver\1.2\SCP-Pixel-Containment.apk'
```

- 当前预设 `gradle_build/use_gradle_build=true`：首包要联网下 Gradle/AGP，慢；不需要 Android 插件时改 `false` 会快很多。
- 预设只开 `arm64-v8a`，`min_sdk`/`target_sdk` 留空用默认。
- `package/unique_name="com.scppixeContainmentl.lan"` —— **换包名会导致旧安装无法覆盖升级**。

### 7.4 已导出的包（12-13）

| 路径 | 时间 | 签名 |
| --- | --- | --- |
| `ver\1.2\SCP-Pixel-Containment.apk`（108 MB，versionCode **4**） | 12-13 11:52 | ✅ 自建 release（`CN=SCP Pixel Containment…`，SHA-256 `ac63ab41…`） |
| `ver\1.2\SCP-Pixel-Containment.exe`（144 MB） | 12-13 11:52 | 不涉及 |
| `ver\1.1\*` | 12-13 10:28 / 11:09 | ⚠️ Godot 默认 debug 签名，已被 1.2 取代 |
| `ver\0.1.1\*` | 12-12 | 旧版，仅存档参考 |

核对签名：

```powershell
& "C:\Users\Administrator\AppData\Roaming\Godot\android-sdk\build-tools\35.0.0\apksigner.bat" `
  verify --print-certs E:\mcgame\ver\1.2\SCP-Pixel-Containment.apk
```

---

## 8. 还没解决的问题

### P1 — 功能缺口

1. **新 SCP 无专属美术**：682 / 457 / 966 / 035 / 008 / 999 全用 MC 原版 sheet + tint（682 铁傀儡、457 女巫、966 Alex…），只有 131 是自绘（`scp131_sheet.png`，96×24 四帧）。要补就按这个规格画。
2. **MTF 不再出现在任何区域**：旧地图环境刷怪清空后，MTF 只剩数据行；所有层没有「游荡怪」，只有收容舱 Boss，走廊偏空。
3. **档案语义在 Boss 形态失效**：173 的注视冻结、096 接触秒杀、106 穿墙腐蚀在 Boss 战里不生效（代码还在普通实体脚本里，但没有普通刷怪入口）。

### P2 — 体验 / 工程债

4. **Boss 战空间偏窄**：走廊 3 格高（48px）、两闸门间约 9 格宽；682 放大 1.35 倍后的躲避手感需要实机调。
5. **闸门美术**是 `iron_door_bottom.png` 叠 3 段，不是专用卷帘门；开启动画只有位移 + 淡出。
6. **灵敏度语义有限**：鼠标灵敏度只影响镜头前探距离；摇杆灵敏度只影响输出倍率。
7. **两套音量会互相覆盖**：SCP `Settings` 与肉鸽设置面板都写 Master/BGM/SFX 总线，谁最后写谁生效（返回 SCP 菜单时会 `Settings.apply_audio()` 恢复）。
8. **按键绑定全局共享**：改 `move_up` 等动作同时影响肉鸽（同名 InputMap 动作）。
9. **存档 v1/v2 → v3 迁移只有代码**，没有真实旧档样本验证。

---

## 9. 踩坑备忘（这轮踩过的）

1. **测试脚本别把 `Entities.get_child(0)` 当 Boss**：实体受伤会把伤害飘字挂到 `Entities` 下。用 `has_method("take_damage") and get("is_boss") == true` 过滤（`smoke.gd` 的 `boss_nodes()`）。
2. **headless 的帧数 ≠ 真实时间**：`create_timer(0.22)` 这类计时器只 `await 30 process_frame` 可能还没到；等状态变化用 `Time.get_ticks_msec()` 轮询。
3. **`--script` 里 `root.push_input()` 不会派发到节点**：测触摸回调要直接调 `pad._input(event)`；真机由引擎派发同一批事件。
4. **`Control` 没有 `to_local()`**（那是 `Node2D` 的）：屏幕坐标转本地用 `screen_pos - get_global_rect().position`。
5. **`get_tree()` 在 `extends SceneTree` 的测试脚本里不存在**：直接写 `paused = false`。
6. **只处理 GUI 模拟鼠标做摇杆会出 bug**：双指串味、滑出控件丢 release，必须处理 `InputEventScreenTouch/ScreenDrag`。
7. **ps1 存成 UTF-8 with BOM**，否则中文路径乱码；Python 改项目文件用 `encoding='utf-8', newline=''`（LF、无 BOM）。
8. **新建 `.tscn` 别忘了根节点 `script = ExtResource(...)`**；物理回调（`body_entered`）里加节点要 `call_deferred()`。
9. **`--script` 模式编译期看不到 autoload**：用 `root.get_node("Settings")`。
10. **`headless --export-release` 前必须先 `--import` 一次**（新加资源/脚本 uid 没生成会报错）。
11. **暂停 = 触控层整层隐藏，会顺手藏掉"关闭"入口**：背包面板打开就 `get_tree().paused = true`，`touch_controls._process` 一看到暂停就把整层 `visible = false`，于是手机上点开背包后连「背包」键都没了——同类问题也会出现在任何"暂停 + 需要点击关闭"的全屏面板上。现在暂停中只留「背包」键、面板内加关闭按钮；以后新增全屏面板，记得检查触控层的可见性条件。

---

## 10. 下一步建议顺序

1. 实机打一遍从宿舍到 O5（5×5 个收容舱），重点看 Boss 血量/伤害/走廊宽度和摇杆手感（代码层已验，手感只能人试）。
2. 手机装 `ver\1.2\SCP-Pixel-Containment.apk`（versionCode 4，可直接覆盖安装），验证：摇杆推着走不粘、松手停、双指（摇杆+攻击）不串、**点「背包」开面板后能再用「背包」键 / 面板「关闭」按钮关掉**、击杀回满血、彩蛋、肉鸽模式能不能玩。
3. 视需要补 P1 三项（专属美术 / 游荡怪 / 173-096-106 的档案行为）。
4. 想清工程债就挑 P2-7（音量统一到 `Settings`）和 P2-8（按键绑定按模式分开）。
5. 每次打包前改一次 `version/code`（现在 3）和版本号，避免手机端覆盖安装出问题。
