# Desktop Fighter 交接总结与项目记忆

> 更新日期：2026-08-14  
> 项目技术：Godot 4.7.1 / GDScript / Windows 原生 C# Helper  
> 当前目标：Windows 与 macOS 桌面底部的透明 2D 沙盒角色，重点是恶搞动作、轻量互动与简单攻击，不做传统格斗游戏。

## 1. 接手前必须遵守的产品边界

1. **不做血条机制。**
   - 不增加生命条、胜负、死亡、回合、对手 AI 或传统战斗 UI。
   - 训练假人内部的 `100` 点耐久只用于自动测试三次命中，不能在画面上展示，也不能扩展成正式生命值系统。
2. **J 攻击已经从文件挥击改为徒手三连拳。**
   - 攻击过程中角色手里不能出现文件。
   - 任何动作中角色手里都不能出现文件。
3. **攻击没有前摇。**
   - 按下 `J` 后第一拳立即生效，不能重新加入 startup。
4. **角色美术必须是正面平视的纯 2D 像素画。**
   - 不允许手臂或身体出现 3D 透视、朝镜头伸出的透视缩短，或违反人体骨骼的扭转。
   - 新动作必须以 idle 为比例与落脚线基准；屈腿时头部可以低于 idle，但身体、头部与腿部比例不能被拉长。
5. **美术确认流程。**
   - 新动作先生成带普通底色或检查底色的关键帧供确认。
   - 用户明确确认后，才制作正式透明 PNG。
6. 不要修改已经确认的桌面输入、托盘和鼠标穿透规则，除非用户明确要求。

## 2. 当前操作方式

- `A / D`：水平移动。
- `Space`：落地时跳跃。
- `J`：按一次自动完成“左拳—右拳—左拳”快速三连击。
- `K`：一次性瞬移闪避；按住 `A/D` 向对应方向闪移，未按方向时向身后闪移；显示层沿路径平滑滑动并留下四张 idle 残影。
- `L`：持续下跪哭泣；闭嘴流泪与张嘴哭喊两帧以 3 FPS 循环，再次按 `L` 或输入移动/跳跃/攻击会结束。
- `Esc`：退出操控。
- 托盘菜单负责进入/退出操控、显示/隐藏窗口、切换显示器和调整显示大小。

## 3. macOS、Retina 与多分辨率适配

显示适配已经实现，不要退回关闭 HiDPI 或逐个放大角色节点的方案。

- 根窗口使用 `Window.CONTENT_SCALE_MODE_CANVAS_ITEMS`。
- 显示器 DPI 与用户档位共同决定渲染倍率，窗口、角色、碰撞、攻击范围、移动、跳跃和输入使用同一套逻辑坐标。
- 三档显示大小：
  - `STANDARD`：角色约 `100 pt`。
  - `LARGE`：角色约 `120 pt`，默认档。
  - `EXTRA_LARGE`：角色约 `160 pt`，窗口高度会同步增加。
- 默认桌面区域约 `240` 逻辑像素高；屏幕空间不足时自动限制倍率。
- 大小偏好保存到 `user://display.cfg` 的 `display/size_tier`。
- 配置缺失、类型错误或数值损坏时回退到 `LARGE`。
- 切换显示器或显示器 DPI 变化时会重新布局。
- 训练假人高度为 `110` 逻辑单位，略矮于默认角色。
- 控制提示会根据虚拟画布宽度收缩。

关键文件：

- `scripts/display_layout.gd`
- `scripts/main.gd`
- `tests/display_layout_test.gd`
- `project.godot`

## 4. 正式角色素材状态

### 已接入正式透明素材

- Idle 睁眼/眨眼：`assets/fighter/businessman/idle-blink-v1/`
- Run 四帧循环：`assets/fighter/businessman/run-v1/`
- Jump 单帧腾空与四帧落地灰尘：`assets/fighter/businessman/jump-v1/`
- J 三连拳三张正式透明关键帧：`assets/fighter/businessman/attack-triple-v1/`

三连拳正式文件：

```text
businessman-punch-triple-frame-01.png  左拳命中
businessman-punch-triple-frame-02.png  收拳/防守过渡
businessman-punch-triple-frame-03.png  右拳命中
```

素材规格：

- 单帧画布：`432 × 512` RGBA。
- 攻击帧脚底基准线：源图 `y = 507`。
- 游戏内缩放：`0.26`。
- 攻击 Sprite 的 Y 偏移：`-65.26`，保证脚底与 idle/run 共用同一落脚线。
- 角色朝左时复用右向素材，由 `FighterVisual` 父节点水平镜像，不对 Sprite 再做一次 `flip_h`。

Jump 与落地灰尘规格：

- 单帧画布：`576 × 512` RGBA。
- 跳跃全过程只使用 `businessman-jump-frame-01.png` 一帧自然展翅姿势。
- 跳跃与灰尘源图落脚基准线均为 `y = 500`，游戏内缩放 `0.26`，Sprite Y 偏移 `-63.44`。
- 落地后角色立即复用原 idle；灰尘是独立的四帧一次性 Sprite，`12 FPS`、约 `0.33` 秒，从大幅爆尘逐渐破碎并降低透明度。
- 灰尘固定在实际落地点，不随人物落地后的水平移动继续漂移。

### 审核素材

- 历史审核图和基准线对比图保存在：
  - `assets/fighter/businessman/attack-triple-v1-review/`
- Jump 审核图保存在：
  - `assets/fighter/businessman/jump-v1-review/`
- QA 预览和整张 sheet 保存在正式目录中，但不会进入导出包。
- `export_presets.cfg` 已同时为 Windows 和 macOS 排除审核目录、QA 预览及 sheet；正式包只携带三张实际使用的攻击帧。

### 仍为程序化占位、以后可继续制作的动作

- K 瞬移闪避（复用 idle 的四张半透明路径残影）
- 左右张望
- 打瞌睡
- 文件扇风

这些动作在 `scripts/fighter_visual.gd` 中仍使用简单多边形、旋转和缩放表现。

## 5. J 自动三连击逻辑

控制器：`scripts/fighter_controller.gd`  
显示层：`scripts/fighter_visual.gd`  
攻击范围：`scenes/fighter.tscn` 的 `AttackHitbox`

固定播放序列：

```text
素材帧：1 → 2 → 3 → 2 → 1 → 2 → idle
语义：左拳 → 收拳 → 右拳 → 收拳 → 左拳 → 收拳 → 待机
时长： 2    2      2      2      3      4 个物理帧
```

- 总时长 `15` 个物理帧，在 60 Hz 下约 `0.25` 秒。
- 第 1、3、5 个步骤是命中窗口，分别对应 strike `0 / 1 / 2`。
- 每一拳对同一个 Hurtbox 最多命中一次；进入下一拳时才清空该拳的目标记录。
- 完整三连击最多对同一个训练假人命中三次。
- 默认每拳测试伤害为 `10`，只是为了自动断言，不代表生命值玩法。
- 攻击期间锁定移动和跳跃。
- 三连击期间再次按 `J` 会被忽略，不重启、不排队。
- 三连击期间按 `K/L` 不会替换或延长攻击。
- 失焦、退出操控或暂停会立即取消剩余连击，并回到待机状态。
- 攻击显示只使用三张透明 Sprite，不显示 `FileProp`。

## 6. 窗口与状态规则

- 窗口透明、无边框、不可缩放、保持置顶，贴在目标显示器工作区底部。
- 角色落脚线与任务栏上沿保留 `4 px` 安全距离，不绘制地面背景。
- 状态分为 `PASSIVE / CONTROLLED / SUSPENDED`。
- `PASSIVE`：鼠标穿透，角色保持待机，不会自行触发动作。
- 台词气泡不属于自主肢体动作：只要窗口可见，`PASSIVE / CONTROLLED / SUSPENDED` 的待机状态均可随机显示 PUA 语录；退出操控不应停用，只有隐藏窗口才清除并暂停。
- 台词权重固定为：AI／职场 PUA 60%、开会发散 20%、没有主见 10%、盲从海外 7%、论文 3%。动作台词按 `blink / kneel / attack / jump / landed` 分池。
- 气泡视觉固定为纯白背景、2 px 纯黑边框、12 px 圆角、16 px 字号；箭头只描两条斜边，禁止在箭头与框体连接处绘制黑色横线。
- 首次游戏布局必须把人物放在可活动区域水平正中；后续布局更新不得重置人物 X 坐标。
- `CONTROLLED`：读取角色键盘操作。
- `SUSPENDED`：操控失焦后立即清空输入，不在后台继续移动或攻击；重新获得焦点后恢复，但要求用户重新按键。
- Windows 跨进程鼠标穿透依赖同目录的 `WindowInputHelper.exe`。
- Godot 的整窗穿透标志和鼠标穿透多边形不能替代 Windows 原生 Helper；不要重新走已经验证失败的方案。
- 从最小化恢复窗口后，需要立即并延迟约 150 ms 重应用 Windows 输入样式。

## 7. 训练假人

- 场景：`scenes/training_dummy.tscn`
- 脚本：`scripts/training_dummy.gd`
- 可见外形、CharacterBody 碰撞体和 Hurtbox 均为 `48 × 60` 逻辑单位，确保角色可跳过。
- 受击后闪白、获得击退，并在窗口边界向内反弹。
- 内部耐久仅供测试，禁止添加血条或胜负逻辑。

## 8. 测试状态

2026-08-14 最后一次 macOS 全量玩法测试：**54 项全部通过**。

- 显示布局测试：14 项。
- 角色控制测试：22 项。
- 战斗测试：18 项。

战斗测试覆盖：

- `J` 无前摇，第一拳立即生效。
- 单次按键自动完成左—右—左三拳。
- 三个命中窗口分别使用视觉帧 `0 / 2 / 0`。
- 每拳只对同一目标命中一次。
- 连击结束回到 idle。
- 连击中重复按 `J` 不重启。
- 暂停取消剩余攻击，不会后台命中。
- `K/L` 不替换或延长连击。
- 训练假人边界反弹。

macOS 测试命令：

```bash
./scripts/test_macos.sh
```

Windows 玩法测试命令：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\test_gameplay.ps1
```

## 9. 构建状态

macOS 应用已经成功导出，并通过 ad-hoc 签名校验：

```text
builds/macos/Desktop Fighter.app
```

构建命令：

```bash
./scripts/build_macos.sh
```

Windows 导出预设已在 macOS 上完成资源与脚本编译验证。正式 Windows 开发包仍应在 Windows 环境运行以下脚本，以同时生成原生输入 Helper：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build_dev.ps1
```

Windows 成品必须保持以下文件在同一目录：

```text
desktop-fighter.exe
desktop-fighter.pck
WindowInputHelper.exe
```

## 10. 当前关键文件

```text
project.godot                         Godot 项目配置
export_presets.cfg                   Windows/macOS 导出配置与审核素材排除规则
scenes/main.tscn                     主场景
scenes/fighter.tscn                  角色碰撞与攻击范围
scenes/training_dummy.tscn           训练假人
scripts/main.gd                      窗口、托盘、显示器、状态和布局
scripts/display_layout.gd            DPI、显示档位和虚拟画布计算
scripts/fighter_controller.gd        输入、移动、动作与三连击判定
scripts/fighter_visual.gd            正式 Sprite 与程序化占位动作显示
scripts/training_dummy.gd            假人受击、击退与边界回弹
tests/display_layout_test.gd         多分辨率与配置测试
tests/fighter_controller_test.gd     移动、跳跃和表现动作测试
tests/combat_test.gd                 三连击和假人测试
README.md                            运行、构建与人工验收说明
MEMORY.md                            旧版持续记忆，部分历史信息仍可参考
HANDOFF.md                           本交接文件，以本文件的新规则为准
```

## 11. 后续建议顺序

1. 先在真实 macOS 窗口中人工检查三连拳的速度、落脚线和命中距离。
2. 如果节奏需要调整，只修改 `ATTACK_STEP_DURATIONS`，不要增加前摇或额外美术帧。
3. L 下跪动作仍按“关键帧确认 → 比例/落脚线确认 → 透明图”的流程制作；K 瞬移复用现有 idle 残影，不需要新美术。
4. 在真实 Windows 图形会话中重新构建并回归托盘、鼠标穿透、失焦暂停和隐藏恢复。
5. 不要把项目扩展成血条、对手 AI、胜负或回合制格斗。

## 12. 新对话建议开场

```text
请先完整阅读项目根目录的 HANDOFF.md，并检查当前代码。以 HANDOFF.md 中的产品边界和已确认美术规则为准：不做血条、胜负、对手 AI 或回合系统；J 是无前摇的左—右—左自动三连拳，攻击时不拿文件。新美术先做非透明关键帧并和 idle 对齐，得到我确认后再制作透明图。不要修改已确认的窗口、DPI、托盘和鼠标穿透规则。
```
