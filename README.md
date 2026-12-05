# 小城日常 · City Life

傍晚六点，街灯一盏盏亮起来。没有任务，没有倒计时——只是在这样一座小城里，走走停停。

一个 Godot 4.5 做的第一人称 3D 城市漫游 Demo：程序化生成的小城、可以上下车的环城公交、能走动的车厢内饰。

![街景](docs/hero.jpg)

## 下载

Windows 10 / 11：单文件免安装，下载后用 7-Zip / NanaZip 解压，双击 `CityLife.exe` 即可。

Android：横屏 APK（minSdk 24 / targetSdk 35，arm64），解压后安装；左下虚拟摇杆，右下「跳 / 跑 / 乘车」按钮，右侧拖动转视角。

| 版本 | Windows | Android | 说明 |
| --- | --- | --- | --- |
| v2.4.0 | [CityLife_windows_v2.4.0.7z](releases/CityLife_windows_v2.4.0.7z) | [CityLife_android_v2.4.0.7z](releases/CityLife_android_v2.4.0.7z) | 最新：接着上次玩：退出、暂停、直接关窗口时都会记下你站的位置和朝向，下次启动直接出现在原地，主菜单按钮也变成「继续游戏」；钱、单数、字数还是按账号存在本机。 |
| v2.3.0 | [CityLife_windows_v2.3.0.7z](releases/CityLife_windows_v2.3.0.7z) | [CityLife_android_v2.3.0.7z](releases/CityLife_android_v2.3.0.7z) | 历史版本：官网多了账号系统：右上角「登录」可以注册和登录，账号密码存在 Cloudflare 的 KV 里，密码只存加盐哈希（PBKDF2-SHA256 揉 10 万次），明文密码不上服务器也不落盘；登录状态用 30 天的凭证保持，关掉网页再打开还是登录着。 |
| v2.2.2 | [CityLife_windows_v2.2.2.7z](releases/CityLife_windows_v2.2.2.7z) | [CityLife_android_v2.2.2.7z](releases/CityLife_android_v2.2.2.7z) | 历史版本：车厢连接处不再漏人：原来两节车之间那块补板比车厢地板高 7 厘米、窄 20 厘米，走过去像踩空；现在补板和车厢地板同高同宽，另外整列车铺了一条从车头到车尾贯通的碰撞地板，接缝处再怎么走都踩得实。 |
| v2.2.1 | [CityLife_windows_v2.2.1.7z](releases/CityLife_windows_v2.2.1.7z) | [CityLife_android_v2.2.1.7z](releases/CityLife_android_v2.2.1.7z) | 历史版本：补出入口：住宅东立面 1F 原来根本没开门（判断写成了 f==0，永远不成立），整栋楼没门也没门厅——现在有雨棚、两根立柱、往外开的玻璃门、两侧落地窗，门厅里有信箱、公告栏、长椅、绿植和楼名牌。写字楼 1F 的玻璃幕墙原来有一道 1.05 米高的窗下墙横在门洞前面，看着有门其实进不去，已经把这面墙让开了。 |
| v2.2.0 | [CityLife_windows_v2.2.0.7z](releases/CityLife_windows_v2.2.0.7z) | [CityLife_android_v2.2.0.7z](releases/CityLife_android_v2.2.0.7z) | 历史版本：地铁站旁两栋楼重做：西边一栋六层住宅「小城公寓 · 3 号楼」，东边一栋 33 层写字楼「小城国际」，两栋都占满整块街区，不再和随机楼重叠。 |
| v2.1.4 | [CityLife_windows_v2.1.4.7z](releases/CityLife_windows_v2.1.4.7z) | [CityLife_android_v2.1.4.7z](releases/CityLife_android_v2.1.4.7z) | 历史版本：修出入口顶上那块吊牌浮空：牌子原来挂在雨棚外面（雨棚前沿往前 0.8 米），两根吊杆往上够不到棚顶，看着就是两块牌子在空中飘。 |
| v2.1.3 | [CityLife_windows_v2.1.3.7z](releases/CityLife_windows_v2.1.3.7z) | [CityLife_android_v2.1.3.7z](releases/CityLife_android_v2.1.3.7z) | 历史版本：围栏加在出入口地上部分后部：梯井靠站房那一侧的临空边，沿整个洞口宽度（约 9 米）做一道玻璃栏板 + 扶手 + 立柱，两端接到原有左右侧栏板，把地上洞口围成三面闭合，只在雨棚那一侧留口子进出。 |
| v2.1.2 | [CityLife_windows_v2.1.2.7z](releases/CityLife_windows_v2.1.2.7z) | [CityLife_android_v2.1.2.7z](releases/CityLife_android_v2.1.2.7z) | 历史版本：地铁站后面补上一圈人行护栏：站前广场靠街那一侧（含两个侧角）立起白色立柱 + 双横杆护栏，中间留 9 米宽的口子当过道，不会把人锁在广场里。 |
| v2.1.1 | [CityLife_windows_v2.1.1.7z](releases/CityLife_windows_v2.1.1.7z) | [CityLife_android_v2.1.1.7z](releases/CityLife_android_v2.1.1.7z) | 历史版本：门楣导向牌的箭头改成跟着列车的真实开行方向走：列车往东开就是「← ① 往 滨河公园」，反过来开就翻成「往 小城广场 ① →」，不再固定一个方向。 |
| v2.1.0 | [CityLife_windows_v2.1.0.7z](releases/CityLife_windows_v2.1.0.7z) | [CityLife_android_v2.1.0.7z](releases/CityLife_android_v2.1.0.7z) | 历史版本：房间内文字聊天上线：进房后按回车（或 T、或点右上角「聊天」）弹出输入框，打字回车就发出去，房间所有人都能看到；Esc 取消。 |
| v2.0.0 | [CityLife_windows_v2.0.0.7z](releases/CityLife_windows_v2.0.0.7z) | [CityLife_android_v2.0.0.7z](releases/CityLife_android_v2.0.0.7z) | 历史版本：版本号从 2026.11.29-xx 的流水号改成正式版本号，这一版是 v2.0.0：不是补丁，是加了一整套新玩法。 |
| v2026.11.29-18 | [CityLife_windows_v2026.11.29-18.7z](releases/CityLife_windows_v2026.11.29-18.7z) | [CityLife_android_v2026.11.29-18.7z](releases/CityLife_android_v2026.11.29-18.7z) | 历史版本：屏蔽门每扇门的门楣上都加了导向牌：「往 小城广场 ① ←」/「往 滨河公园 ② →」，箭头按真实开行方向走，不再是贴在两扇门中间的固定段上。 |
| v2026.11.29-17 | [CityLife_windows_v2026.11.29-17.7z](releases/CityLife_windows_v2026.11.29-17.7z) | [CityLife_android_v2026.11.29-17.7z](releases/CityLife_android_v2026.11.29-17.7z) | 历史版本：屏蔽门固定段上加了导向牌：白底牌面写着「往 小城广场」或「往 滨河公园」，右边是圆形站台号（1 号 / 2 号站台），再往外是开行方向箭头；牌面下半截是 1 号线三站线路图，本站那个点加粗、比别的点大一圈。 |
| v2026.11.29-16 | [CityLife_windows_v2026.11.29-16.7z](releases/CityLife_windows_v2026.11.29-16.7z) | [CityLife_android_v2026.11.29-16.7z](releases/CityLife_android_v2026.11.29-16.7z) | 历史版本：西行列车开门开错边：车体为了反向行驶整体绕 Y 转了 180°，车身局部 z 也跟着翻，但门侧判定只算了轨道在哪一侧，没算这个 180°，结果只有东行那列车开对，西行那列开的是背对站台的门。现在按「轨道侧 × 行驶方向」算，两列车都只开朝站台的一侧。屏蔽门同步改成「开某一侧时把另一侧关回去」，换边停靠不会残留上一侧的开启状态。 |
| v2026.11.29-15 | [CityLife_windows_v2026.11.29-15.7z](releases/CityLife_windows_v2026.11.29-15.7z) | [CityLife_android_v2026.11.29-15.7z](releases/CityLife_android_v2026.11.29-15.7z) | 历史版本：站台 PIDS 行尾那个红圈是「站台号」——同一个车站里的第几号站台（岛式站台两侧各是一个站台），不是线路上第几个车站。之前整屏每一行都印着 1；现在每行印的是那班车实际停靠的站台号：本站台侧是 2 号、对侧是 1 号，三行按「本站台下一班 / 对侧下一班 / 本站台再下一班」排，所以红圈会 2、1、2 这样跟着走。 |
| v2026.11.29-14 | [CityLife_windows_v2026.11.29-14.7z](releases/CityLife_windows_v2026.11.29-14.7z) | [CityLife_android_v2026.11.29-14.7z](releases/CityLife_android_v2026.11.29-14.7z) | 历史版本：列车靠站只开朝站台那一侧的车门：之前车身两侧 18 组门板一起滑开，站在站台能看见背面那侧也敞着，现在非站台侧门板和挡门碰撞体全程闭合，屏蔽门也只在停靠的那一侧开。 |
| v2026.11.29-13 | [CityLife_windows_v2026.11.29-13.7z](releases/CityLife_windows_v2026.11.29-13.7z) | [CityLife_android_v2026.11.29-13.7z](releases/CityLife_android_v2026.11.29-13.7z) | 历史版本：楼梯重做成真正的踏步：之前楼梯底板贴着踏面铺，30 级台阶被糊成一整块白色斜坡；现在底板、侧板整体沉到踏步以下，踏步高度、踢面、防滑条一级一级都看得清，走上去也是一级一级。 |
| v2026.11.29-12 | [CityLife_windows_v2026.11.29-12.7z](releases/CityLife_windows_v2026.11.29-12.7z) | [CityLife_android_v2026.11.29-12.7z](releases/CityLife_android_v2026.11.29-12.7z) | 历史版本：官网新增「下一版进度」倒计时：接到新需求就把预估收工时间挂上去，没有需求时显示「当前未产生更新规划」；倒计时按实际难度上下浮动几秒，页面下方已注明这一点。 |
| v2026.11.29-11 | [CityLife_windows_v2026.11.29-11.7z](releases/CityLife_windows_v2026.11.29-11.7z) | [CityLife_android_v2026.11.29-11.7z](releases/CityLife_android_v2026.11.29-11.7z) | 历史版本：屏蔽门补上整片碰撞，门关着时再也穿不过去；列车开门后门扇滑进侧槽，门洞留出完整通道。 |
| v2026.11.29-10 | [CityLife_windows_v2026.11.29-10.7z](releases/CityLife_windows_v2026.11.29-10.7z) | [CityLife_android_v2026.11.29-10.7z](releases/CityLife_android_v2026.11.29-10.7z) | 历史版本：地铁站整体精修：入口从街面到站厅重做成「14 级 → 1.72 m 休息平台 → 14 级」，每级带不锈钢防滑条，两侧墙面有线路色块、站名大字和“Metro Line 1”。 |
| v2026.11.29-9 | [CityLife_windows_v2026.11.29-9.7z](releases/CityLife_windows_v2026.11.29-9.7z) | — | 历史版本：新增地铁 1 号线：沿城南主干道地下东西向跑，三站「小城广场 / 市图书馆 / 滨河公园」，街面有玻璃雨棚出入口和红色 M 灯箱。 |
| v2026.11.28-8 | [CityLife_windows_v2026.11.28-8.7z](releases/CityLife_windows_v2026.11.28-8.7z) | [CityLife_android_v2026.11.28-8.7z](releases/CityLife_android_v2026.11.28-8.7z) | 历史版本：修掉“从后门直接走出去会掉出地图”：以前人一旦迈出车门就脱离世界碰撞，一直往下掉；现在迈出门框当场算下车，落点自动贴地面（站台或路面）。 |
| v2026.11.28-7 | [CityLife_windows_v2026.11.28-7.7z](releases/CityLife_windows_v2026.11.28-7.7z) | [CityLife_android_v2026.11.28-7.7z](releases/CityLife_android_v2026.11.28-7.7z) | 历史版本：新增 Android 版（横屏 APK）：左下虚拟摇杆 + 右下“跳 / 跑 / 乘车”按钮，右侧拖动转视角。 |
| v2026.11.28-6 | [CityLife_windows_v2026.11.28-6.7z](releases/CityLife_windows_v2026.11.28-6.7z) | — | 历史版本：车门打开后走到门口直接上车，不用再按 E；下车也是走到车门就走出去。 |
| v2026.11.28-5 | [CityLife_windows_v2026.11.28-5.7z](releases/CityLife_windows_v2026.11.28-5.7z) | — | 历史版本：车窗真正通透：车身拆成上下两段，窗带后面不再是白壳，坐在车里能看到两侧的街景与楼体。 |
| v2026.11.28-4 | [CityLife_windows_v2026.11.28-4.7z](releases/CityLife_windows_v2026.11.28-4.7z) | — | 历史版本：新增公交系统：3 路环城线绕城一圈（全长约 474 m），两辆车对开发车、自动进站开门。 |
| v2026.11.28-3 | [CityLife_windows_v2026.11.28-3.7z](releases/CityLife_windows_v2026.11.28-3.7z) | — | 历史版本：下载改为官网直链：点按钮直接下载，不再是浏览器内拼接分片。 |
| v2026.11.28-2 | [CityLife_windows_v2026.11.28-2.7z](releases/CityLife_windows_v2026.11.28-2.7z) | — | 历史版本：上线官网：介绍、宣传与下载一页搞定。 |
| v2026.11.28-1 | [CityLife_windows_v2026.11.28-1.7z](releases/CityLife_windows_v2026.11.28-1.7z) | — | 历史版本：首个 Windows 单文件 exe：资源内嵌，免安装。 |

官网（只保留最新两版）：<https://xcrc.pages.dev>

## 现在能玩到什么

- **第一人称漫游**：WASD / 方向键移动，Shift 加速，空格跳，鼠标看四周，ESC 菜单；安卓端为虚拟摇杆 + 触屏按钮。
- **程序化城市**：街区、路面、路缘、楼体、窗户全部按画质档随机生成，越靠市中心楼越高。
- **主菜单与设置**：主音量、鼠标灵敏度、全屏、三档画质、七档分辨率（1280×720 ～ 3840×2160），设置写进 `user://settings.cfg`。
- **环城公交**：922 m 环线、4 辆车对开发车、4 个站台（小城广场 / 南门市场 / 咖啡馆街 / 旧书店），站牌灯箱带线路图、首末班与票价。
- **能进车厢**：靠站开门后走到门口自动上车，车厢里可以自由走动（十排双人座椅、行李架、扶手、司机位、报站屏），随时走到车门下车。

![车厢](docs/bus_int.jpg)
![公交与站台](docs/bus_front.jpg)

## 工程结构

```
game/            Godot 4.5 工程（scripts / scenes / shaders / assets）
  scripts/city_builder.gd   程序化城市
  scripts/bus.gd            公交建模与运行
  scripts/bus_route.gd      环线生成（沿真实路网）
  scripts/bus_stop.gd       站台与站牌
  scripts/transit_system.gd 线路调度
  tests/ tools/             自测与截图脚本
site/            官网静态页（介绍 / 宣传 / 下载）
releases/        历史版本安装包（7z）
docs/            截图
```

## 本地运行与打包

```bash
# 运行（需要 Godot 4.5.x）
godot --path game

# 自测
cd game && make test          # 主流程冒烟测试
godot --headless --script res://tools/test_bus.gd   # 公交系统测试

# 导出 Windows 单文件 exe
cd game && make export-windows   # 产物在 game/build/windows/CityLife.exe
```

导出预设已把 `shots/ tools/ tests/ *.md build/` 排除在包外，exe 约 99 MB（资源全部内嵌，免安装）。

## 版本记录

见 [CHANGELOG.md](CHANGELOG.md)。

## 说明

素材与代码为本项目自建（中文使用 Noto Sans SC 子集字体，遵循 SIL Open Font License）。这是个人练手 Demo，欢迎提 issue 说想加的玩法：生活向的小事、店铺、天气、日夜循环都在排队。
