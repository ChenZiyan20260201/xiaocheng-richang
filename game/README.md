# 小城日常 City Life（Godot 4.5.2 · 3D）

生活向 3D 第一人称城市 Demo。当前阶段只有移动，主菜单与设置已完整可用。城市是程序化生成的，没有外部美术资源。

## 玩法与操作

| 操作 | 按键 |
| --- | --- |
| 前后左右 | WASD / 方向键 |
| 加速跑 | Shift |
| 跳跃 | 空格 |
| 视角 | 鼠标 |
| 暂停菜单 | ESC |

## 已实现

- **主菜单**：3D 城市背景 + 缓慢环绕镜头，标题、开始游戏 / 设置 / 退出
- **设置面板**：主音量、鼠标灵敏度、全屏、**分辨率**（1280×720 / 1600×900 / 1920×1080 / 2560×1440 / 2560×1600 / 3200×1800 / 3840×2160）、画质（低/中/高），改动即时生效并写入 `user://settings.cfg`
- **分辨率与 UI 缩放**：3D 按窗口原生分辨率渲染（stretch=disabled），UI 由 `scripts/ui_scaler.gd` 按窗口高度整体缩放，2560×1600 下界面不会变小
- **暂停菜单**：ESC 唤起，继续 / 设置 / 返回主菜单，暂停时鼠标自动释放
- **第一人称控制**：加速度插值移动、冲刺、重力与跳跃、视角俯仰限制、轻微头部晃动
- **程序化城市**：街区网格 + 沥青路面 + 道路标线（MultiMesh）+ 楼房（带碰撞），越靠中心楼越高，形成天际线
- **楼房窗户**：`shaders/building.gdshader` 按世界坐标生成窗格，随机点亮，楼体缩放不会拉伸贴图
- **画质分级**：低（4×4 街区、无阴影）/ 中（6×6、阴影）/ 高（7×7、阴影 + 2×MSAA）

## 目录

```
game/
├── project.godot              # 主场景 = scenes/ui/main_menu.tscn，autoload: Settings
├── autoload/settings.gd       # 全局设置 + 持久化
├── scenes/
│   ├── ui/main_menu.tscn      # 主菜单（含 3D 背景与设置面板实例）
│   ├── ui/settings_panel.tscn # 设置面板（主菜单与暂停菜单共用）
│   ├── game/game.tscn         # 游戏场景（环境光、太阳、城市、玩家、暂停层）
│   └── game/player_3d.tscn    # CharacterBody3D + 相机
├── scripts/
│   ├── city_builder.gd        # 城市生成
│   ├── player_3d.gd           # 第一人称控制
│   ├── main_menu.gd / game.gd # 菜单与游戏流程
│   ├── settings_panel.gd      # 设置面板逻辑
│   ├── ui_style.gd            # 统一 UI 样式（class_name UIStyle）
│   ├── ui_scaler.gd           # UI 根节点按窗口缩放
│   └── menu_camera.gd         # 菜单环绕镜头
├── shaders/building.gdshader  # 程序化窗户
├── tests/                     # test_3d.tscn 冒烟测试、shots.tscn 截图工具
├── demo2d/                    # 上一版 2D 金币 Demo（保留参考）
└── build/web/                 # Web 导出产物
```

## 常用命令

引擎：`/home/user/tools/godot/godot`（4.5.2.stable）

```bash
cd game
make test          # 无头冒烟测试：菜单 / 城市 / 移动 / 暂停 / 设置持久化
make run           # 有画面运行（Xvfb + 软件渲染），SCENE= 可换场景
make shots MODE=menu OUT=/tmp/menu.png   # 截图：menu / settings / game
make demo          # 录 16 秒自动漫游视频到 /tmp/city.avi
make export-web    # 导出 Web 到 build/web
make export-windows # 导出 Windows 单文件 exe 到 build/windows/CityLife.exe（资源内嵌）
make export-linux   # 导出 Linux 可执行文件到 build/linux
make serve         # 本地起服务，浏览器开 http://127.0.0.1:8000
```

## 环境说明

- 云主机无显示器、无独显：画面走 **OpenGL 兼容模式 + Mesa llvmpipe 软件渲染**，1280×720 约 100ms/帧，仅用于录制验证；真机表现会快很多。
- 导出模板已装在 `~/.local/share/godot/export_templates/4.5.2.stable/`（Web / Linux / Android）。
- 测试用无头模式，物理与信号链路与真机一致（已验证）。

## 下一步可做

1. 玩法：可交互物件、收集/任务、碰撞反馈、音效
2. 城市细节：路灯、行道树、车辆、天空盒替换、昼夜切换
3. 性能：楼体合批（MultiMesh）、LOD、雾中远景剔除
4. 存档、键位自定义、暂停菜单里的画质即时重载
