# Desktop Fighter

## macOS 一键启动

在 Mac 上双击仓库根目录的 `启动游戏.command`。首次运行会下载并缓存 Godot 4.7.1 Universal 版，之后可以离线启动。它同时支持 Intel Mac 和 Apple Silicon。

如果 macOS 首次阻止打开脚本，请在 Finder 中右键该文件并选择“打开”；也可以在“系统设置 → 隐私与安全性”中确认打开。

要生成可独立运行的应用，双击 `构建macOS应用.command`。首次构建还会下载官方导出模板，完成后会生成：

```text
builds/macos/Desktop Fighter.app
```

构建产物使用临时（ad-hoc）签名，适合本机开发和测试。发给其他人时，对方可能仍需右键选择“打开”。面向公开下载的正式版本还需要 Apple Developer ID 签名和公证。

在终端中也可以运行：

```bash
./scripts/start_macos.sh
./scripts/test_macos.sh
./scripts/build_macos.sh
```

macOS 版本复用相同的角色、动作、战斗和托盘状态机。非操控状态使用 Godot 的 macOS 原生鼠标穿透；Windows 专用的 `WindowInputHelper.exe` 不会在 Mac 上启动。

菜单栏的“显示大小”提供“标准（约 100 pt）”“较大（约 120 pt）”和“特大（约 160 pt）”三档，默认使用较大档并记住选择。窗口会结合当前显示器 DPI 自动换算，因此在 MacBook Retina 屏和普通外接显示器之间切换时，角色肉眼尺寸保持接近一致。

## 一键启动（推荐）

每次 `git pull` 后，直接双击仓库根目录的 `启动游戏.cmd`。

它会自动：

1. 首次运行时下载并保存 Godot 4.7.1 便携版；
2. 用当前源码重新生成 Windows 测试包；
3. 启动刚生成的游戏。

不要直接打开 `builds/windows/desktop-fighter.exe`：它是上一次构建的成品，可能比刚拉下来的源码旧。首次下载需要网络；之后可离线构建和启动。

## 下载自动构建包

推送到 `main` 或提交 Pull Request 后，GitHub Actions 会自动构建 Windows 和 macOS 压缩包，可从对应工作流运行的 Artifacts 区域下载，保留 14 天。

推送形如 `v0.1.0` 的版本标签时，同一工作流还会自动创建 GitHub Release，并附上 `Desktop-Fighter-Windows-x64.zip` 和 `Desktop-Fighter-macOS-Universal.zip`。Windows 包解压后直接运行 `desktop-fighter.exe`，不要单独移动或删除同目录下的 `.pck` 和辅助程序。

Windows / macOS 透明桌面沙盒角色原型。当前处于角色动作与互动验证阶段。

## 当前能力

- 透明、无边框、不可缩放、保持置顶的窗口。
- 原生 Windows 系统托盘图标。
- 托盘菜单：根据当前状态动态显示“显示窗口”或“隐藏窗口”，以及“退出”。
- 点击窗口关闭按钮时隐藏到托盘，而不是退出进程。
- Windows Desktop 导出预设。
- 正式视觉阶段已移除窗口红色测试边框、测试底色、状态面板和攻击 Hitbox 可视化。
- 窗口宽度锁定目标显示器工作区，高度固定为 240 逻辑像素。
- 窗口固定在工作区底部，并通过托盘菜单切换目标显示器。
- 托盘进入和退出操控模式；操控中失焦会暂时停止，切回窗口后自动恢复。
- 非操控和操控失焦时整条游戏窗口鼠标穿透；失焦停止状态仍允许通过 `Alt + Tab` 或任务栏重新激活。
- Godot 的整窗穿透标志不能可靠地跨进程传递点击，而多边形方案会同时裁掉可见画面；阶段 3 使用随包附带的 `WindowInputHelper.exe` 显式初始化 Win32 layered window，并切换 `WS_EX_TRANSPARENT` / `WS_EX_NOACTIVATE` 样式。
- Windows 从最小化恢复窗口时可能移除 layered/transparent 扩展样式；显示窗口后会立即并延迟 150ms 重应用当前输入模式。
- 进入操控后的前台聚焦在下一帧执行；这修复了固定 100ms 定时器造成的快速重开托盘菜单抢焦，但不等同于下文记录的窗口白屏问题。
- 操控时获取焦点，Esc 退出，失焦自动暂停。
- 独立 `CharacterBody2D` 角色控制模块，仅在操控状态读取键盘输入。
- `A/D` 水平移动、`Space` 落地跳跃；跳起后使用一张自然展翅的正式透明像素帧，落地时人物立即复用 idle，并在落地点播放约 0.33 秒的四帧大灰尘动画。
- 角色落脚线距离任务栏上沿保留 4 px 安全间距，不绘制地面背景。
- `K` 持续“认错”动作：按一次循环下跪磕头，再按一次退出。
- `L` 一次性“嘲讽”动作：后仰、双手上举并仰头大笑，约 1.2 秒后自动结束。
- 按一次 `J` 自动完成左拳—右拳—左拳快速三连击；攻击动作不使用文件，`K/L` 仅表达角色动作，不产生攻击判定。
- 窗口可见且处于 `PASSIVE` 时，每隔约 4～9 秒随机播放左右张望、打瞌睡或文件扇风。
- 进入 `CONTROLLED` 会立即取消自主动作并恢复待机；`SUSPENDED` 和窗口隐藏时不触发也不计时。
- 操控失焦进入 `SUSPENDED`，立即清空移动、跳跃和特殊动作输入；重新获得焦点后自动恢复操控并要求重新按键。
- `J` 地面攻击没有前摇，第一拳立即生效；整套动画按“左拳—收拳—右拳—收拳—左拳—收拳”播放，约 0.25 秒后自动回到待机。期间锁定水平移动和跳跃，重复按 `J/K/L` 不会重启、延长或替换连击。
- 黑色长方体训练假人拥有独立 Hurtbox 和内部测试耐久计数；每次命中扣减 10 点、触发白色闪烁和击退。该计数只用于自动化断言，不扩展为生命值系统。
- 攻击 Hitbox 只在三次出拳帧参与判定，不再显示调试色块；每一拳对同一目标最多命中一次，因此完整三连击最多命中三次。
- 攻击过程中失焦/暂停会立即取消剩余连击，避免后台继续命中。

## 本地运行

要求 Godot 4.7.1 或兼容的更新稳定版本。

```powershell
godot --path . --editor
```

或直接从 Godot Project Manager 导入本目录的 `project.godot`。

编辑器直接运行只适合验证画面、动作和状态机。`WindowInputHelper.exe` 依赖与主程序放在同一目录，因此鼠标穿透、隐藏恢复和托盘窗口状态必须使用下文生成的 Windows 开发测试包验证。

## 创建 Windows 开发测试包

仓库的 `.tools` 目录被 Git 忽略。本地放置 Godot 4.7.1 免安装版后运行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_dev.ps1
```

输出：

```text
builds/windows/desktop-fighter.exe
builds/windows/desktop-fighter.pck
builds/windows/WindowInputHelper.exe
```

该方式使用编辑器运行时，仅用于阶段验证，体积约 179 MB。正式发布前应安装官方导出模板，生成精简且可签名的发布包；完整导出模板当前约 1.28 GB，因此没有为阶段 1 下载。

构建后可在真实 Windows 图形会话中运行自动点击穿透回归测试：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_click_through.ps1
```

托盘状态与隐藏/显示回归测试：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_tray_window_states.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_tray_window_states.ps1 -RapidReopen
```

该测试会检查进入操控后右键托盘时的角色像素，以及菜单关闭后 50ms、300ms、1s 的内容状态。测试成功会自动删除临时桌面截图；失败时保留截图并输出路径，供诊断使用。

角色控制自动化测试：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_fighter_controller.ps1
```

完整玩法测试（角色控制与战斗）：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_gameplay.ps1
```

## 人工验收

1. 在编辑器中运行，确认透明区域能看到桌面且没有黑色背景。
2. 确认窗口无边框、不可缩放并保持在其他普通窗口之上。
3. 确认 Windows 通知区域出现橙色猫咪图标。
4. 右键托盘图标，测试动态的“显示窗口/隐藏窗口”和“退出”。
5. 隐藏后再次打开菜单，确认菜单项变为“显示窗口”；显示后应变回“隐藏窗口”。
6. 导出 `Windows Desktop` 预设并重复上述检查。
7. 退出后在任务管理器中确认没有残留进程。
8. 从托盘进入操控，确认 `A/D` 移动、`Space` 只能在落地时跳跃；腾空期间只显示自然展翅的一帧，落地立即回到 idle，并播放一次由大到小、逐渐消失的四帧灰尘；角色不会跑出窗口。
9. 按一次 `K`，确认角色持续磕头且松键不停止；再次按 `K`、移动、跳跃或攻击应退出。
10. 按 `L`，确认角色后仰、双手上举并大笑，约 1.2 秒后自动回到待机。
11. 移动中切换到其他窗口，确认角色立即停止；通过 `Alt + Tab` 或任务栏切回后自动恢复操控，并且需要重新按键。
12. 按 `Esc` 退出操控，再次确认下层桌面窗口可接收鼠标点击。
13. 移动到黑色训练假人附近按一次 `J`，确认角色不拿文件，自动打完左—右—左三拳；三拳各触发一次闪白和向攻击方向的击退，随后回到待机。
14. 在三连击尚未结束时切换到其他窗口，确认剩余攻击被取消且不会在后台继续命中。
15. 退出操控并保持窗口可见，等待 4～9 秒，确认角色会随机张望、打瞌睡冒 `Z` 或用文件扇风。
16. 自主动作进行中进入操控，确认动作立即停止并恢复待机；暂停和隐藏窗口不应继续触发。

## 已知边界

- 红色边框是临时调试元素，正式视觉阶段会移除。
- `K/L` 是非战斗表现动作，没有伤害、判定或连招语义；当前仍是几何图形占位表现。
- 当前只有一套固定的地面自动三连击和训练假人，没有空中攻击、取消技、自由连招、格挡、死亡/复位、生命条或战斗回合。
- 不规划生命值 UI、胜负、对手 AI 或回合系统；训练假人的内部数值只供命中自动化测试。
- 透明窗口与托盘必须在真实 Windows 图形会话中人工确认，命令行静态检查无法替代。
- 当前 Windows 测试包是开发包，不是最终发行包。
- Godot 不允许直接隐藏主窗口。阶段 1 的“隐藏窗口”通过最小化实现，窗口可能仍显示在任务栏；真正的仅托盘隐藏将在后续通过独立游戏子窗口或 Windows 原生层实现。
- 已知非阻断问题：窗口处于操控焦点时，人工右键托盘偶尔可见窗口变白、内容消失；先把焦点切到任务栏或其他程序再右键则不出现。当前导出包自动化尚未复现，不得与已修复的“固定 100ms 聚焦抢占托盘菜单”混为一谈。
- 托盘图标左键只负责打开并前置游戏窗口，不再切换隐藏；隐藏窗口仍通过右键托盘菜单执行。
