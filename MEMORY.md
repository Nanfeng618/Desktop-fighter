# Desktop Fighter：新对话记忆

> 新对话先阅读本文件和当前代码。项目位于 `E:\code\desktop-fighter`。

## 目标与技术

- 目标：Windows 桌面底部的小型 2D 像素沙盒角色；重点是恶搞动作、桌面互动和轻量攻击，不做传统胜负格斗。
- 技术：Godot 4.7.1、GDScript、Windows 原生 C# helper。
- 当前进度：窗口规则、角色控制、`J/K/L` 恶搞动作和 AI PUA 文字气泡已完成；PASSIVE 状态保持待机但可以说话。

## 已确认规则

- 窗口占满目标显示器工作区宽度，固定 **240 逻辑像素高**，贴在任务栏上方；已取消“屏幕高度 20%”。
- 窗口不可拖拽、不可跨显示器拖动；托盘菜单选择目标显示器。
- 通过右键托盘菜单进入操控，不通过右键角色进入。
- 非操控/暂停：画面可见、鼠标穿透、不抢键盘焦点。
- 操控失焦自动暂停；`Esc` 退出操控。
- 键位：`A/D` 移动、`Space` 跳跃、`J` 左—右—左自动三连拳、`K` 瞬移闪避、`L` 持续下跪哭泣。
- `K` 是一次性瞬移动作：按住 `A/D` 向对应方向闪移 120 逻辑单位，未按方向时向当前朝向反方向闪移；碰撞立即到达落点，显示层在 0.2 秒内平滑滑动并沿路径留下四张半透明 idle 残影。移动、跳跃、攻击和失焦会打断剩余表现，但不会撤销位移。
- `L` 是持续下跪哭泣：闭嘴流泪与张嘴哭喊两帧以 3 FPS 循环；再次按 `L`、移动、跳跃、攻击和失焦会结束。
- L 下跪的气泡台词固定为“爸爸！我错了”。
- `K/L` 是表现动作，不生成 Hitbox；K 复用已确认的 idle 素材作为残影，L 使用 `kneel-cry-v1` 正式透明双帧素材。
- `PASSIVE` 状态下角色保持待机，不会自行播放动作；操控失焦进入 `SUSPENDED` 后清空输入，通过 `Alt + Tab`、任务栏或托盘左键切回后自动恢复操控。
- 窗口可见时，待机和 J/K/L、跳跃/落地动作可以显示像素文字气泡；退出操控后仍会播放待机 PUA 语录，隐藏窗口才停用。待机分类权重为 AI／职场 PUA 60%、开会 20%、没主见 10%、盲从海外 7%、论文 3%，最近五句不重复。
- 气泡为纯白背景、2 px 黑边、12 px 圆角和 16 px 字号，箭头连接处无黑色横线；人物在应用首次布局时从可活动区域水平正中出现。
- 不做地面背景；角色落脚线与任务栏上沿固定保留 4 px 安全间距。

## 已完成

1. 透明、无边框、不可缩放、置顶窗口；托盘显示/隐藏/退出。
2. 目标显示器工作区布局；窗口底部对齐；托盘切换显示器。
3. `PASSIVE / CONTROLLED / SUSPENDED` 状态；托盘进入/退出操控，失焦暂时停止并在窗口重新获得焦点后自动恢复。
4. 非操控/暂停时的跨进程鼠标穿透，已自动和人工验收通过。
5. 已进入正式视觉阶段：4 px 红色内边框、5% 红底、状态面板和攻击 Hitbox 可视化均已移除。
6. 独立 `FighterController`：仅在 `CONTROLLED` 接收 `A/D/Space/J/K/L`；支持移动、跳跃、动作和窗口水平边界。
7. 失焦和退出操控都会清空方向、跳跃和特殊动作输入；失焦后切回窗口自动恢复，但需要新的按键事件；`Esc` 仍明确退出到 `PASSIVE`。
8. 动画状态已接通：`idle / run / jump / attack / blink / kneel`。Jump 已接入单张自然展翅正式透明帧；落地后立即复用 idle，并在落地点播放四帧、12 FPS 的大灰尘淡出动画。K 的 blink 复用 idle 半透明残影；L 使用两张 384×512、`y=512` 共基线的正式透明帧循环。
9. 按一次 `J` 自动播放左拳—收拳—右拳—收拳—左拳—收拳，没有前摇，约 0.25 秒完成；攻击期间锁定移动/跳跃，重复 `J/K/L` 不会重启、延长或替换连击。正式透明攻击帧位于 `assets/fighter/businessman/attack-triple-v1`，攻击动作不拿文件。
10. 黑色长方体训练假人：高度为 `60` 逻辑单位，角色可跳过；内部保留 100 点测试耐久、Hurtbox、每拳扣减 10 点、白色受击闪烁和击退；该数值只服务自动化断言，不属于生命值系统。每一拳对同一目标最多命中一次，完整三连击最多命中三次。
11. 失焦/暂停会取消正在进行的攻击，防止非操控状态在后台造成命中。
12. PASSIVE 状态不触发角色自主动作，主状态机只负责模式和窗口可见性。
13. 数据化台词位于 `scripts/fighter_dialogue_lines.gd`，气泡与调度位于 `scripts/fighter_dialogue.gd`；气泡不会随角色朝向镜像，并会限制在窗口边缘内。

## 鼠标穿透结论（不要重踩）

- Godot `WINDOW_FLAG_MOUSE_PASSTHROUGH` 不能可靠地把点击传给其他进程。
- `window_set_mouse_passthrough()` 多边形会裁剪可见画面；区域放在窗口外会让整个角色消失。
- 只添加 `WS_EX_TRANSPARENT / WS_EX_NOACTIVATE` 仍然无效。
- 正确方案：`WindowInputHelper.exe` 调用 `SetLayeredWindowAttributes(..., 255)` 初始化 layered window，再按操控状态切换扩展样式。

## 托盘与恢复窗口结论（不要重踩）

- `DisplayServer.window_set_mode(WINDOW_MODE_WINDOWED)` 从最小化恢复时，Win32 的 `WS_EX_LAYERED / WS_EX_TRANSPARENT` 可能被重写，即使 Godot 内部 flag 仍认为已设置。
- `_show_window()` 必须在恢复和前台化后立即重应用当前输入模式，并在 150ms 后再按执行时的当前模式补一次，覆盖异步样式重写。
- 进入操控不能使用固定 100ms 的延迟聚焦；它会与快速重开托盘菜单发生抢焦竞争。当前改为下一帧 `call_deferred` 聚焦。这个修复只针对菜单抢焦，不代表下述窗口白屏问题已解决。

## 已知非阻断问题

- 人工复现：进入 `CONTROLLED`、主窗口仍有焦点时，首次右键托盘图标可能让窗口变白且内容消失；若先点击任务栏或其他程序，再右键托盘则正常。
- 当前 Windows 导出包的自动化未复现白屏。脚本已确认右键前主窗口为前台，并检查菜单打开、关闭后 50ms、300ms、1s 的角色橙色像素；普通和 `-RapidReopen` 路径均保持可见。因此此问题仍为“人工报告、自动化未复现”，不能标记为已修复。
- 继续诊断前先确认复现时的启动方式：编辑器直接运行与 `builds/windows/desktop-fighter.exe` 的原生 helper 路径不同。
- 托盘图标左键只打开并前置游戏窗口，不再切换隐藏；右键菜单保留显式隐藏。

## 构建与测试

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_dev.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_fighter_controller.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_gameplay.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_click_through.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_tray_window_states.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_tray_window_states.ps1 -RapidReopen
```

- 角色控制测试当前结果：22 项通过（移动、跳跃、单次落地信号、落地复用 idle、四帧灰尘播放/自动隐藏、灰尘固定落地点、落地后立即恢复移动、K 持续/切换、L 时长/自动结束、自主动作启动/操控取消、水平边界）。
- 战斗测试当前结果：18 项通过（无前摇首拳、左—右—左三次判定、完整回待机、重复 J 不重启、暂停取消剩余攻击、禁止后台命中及 K/L 冲突）。
- 穿透测试当前结果：`PROBE_PASS lower window received click`。
- 托盘回归当前结果：隐藏→显示后的窗口样式和跨进程点击已通过；聚焦状态右键托盘的内容像素自动检查也通过，但人工报告的偶发白屏仍未复现、未解决。
- `desktop-fighter.exe`、`.pck`、`WindowInputHelper.exe` 必须放在同一目录，不能只复制主 EXE。

## 当前边界与下一步

- 已有最小攻击/受击判定；不规划生命值 UI、胜负、真正对手、AI 或回合系统。训练假人的内部数值只用于测试。
- 当前产品主线是恶搞沙盒角色动作，不是扩建传统格斗系统。
- `K/L` 已有明确动作语义但仍是几何占位，美术素材等轮廓和节奏确认后再接入。
- 隐藏窗口目前通过最小化实现，未来可再改成真正的仅托盘隐藏。
- 下一步先人工验收 K/L 动作的频率、辨识度和打断是否自然；之后再决定扩充装死、装忙、甩锅等动作。命中反馈与输入缓冲只作为优化支线。

## 新对话开场

```text
请先阅读 E:\code\desktop-fighter\MEMORY.md 并检查当前代码。主线是恶搞沙盒角色动作；根据人工反馈调整 K 瞬移、L 下跪哭泣和 J 自动三连拳，不要擅自扩展生命值、对手 AI、胜负或传统回合系统，也不要修改已确认的桌面输入规则。
```
