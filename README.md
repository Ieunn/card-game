# 再来一首！

两位主唱共用一座四人舞台。请乐手登台，挑一个能接上下一句的位置。你留下的搭档，对方也能点来唱。先收满 80 颗心的一方赢。

[开发规范](AGENTS.md) · [架构与扩展](Docs/架构.md) · [回归与性能](Docs/回归.md) · [服务器部署](Server/部署.md) · [改牌和换素材](改牌.md) · [界面约定](Art/界面约定.md) · [舞台美术](Art/舞台美术.md)

![海边主舞台](Art/preview/home.webp)

## 试玩

完整解压 `dist/再来一首-Windows.zip`，或直接进入 `dist/Windows`，保留程序旁边的两个数据目录，打开 `再来一首！.exe`。客户端启动后会自动连线。测试服由主办者独立部署，暂时连不上也能在本机玩。

- **联机对战** 选自己的乐队，寻找另一位在线玩家。洗牌、换牌、出牌、随机效果、计时和胜负都由独立服务器处理。短时断线会自动回到原来的座位。
- **排练室** 你和陪练可以各用一副自己收藏的牌。换难度、练对局，或接着上回没打完的那局继续。第一次进排练室或联机对战会有一段可跳过的彩排。
- **我的乐队** 新建、复制、改名、更换主唱，或删除任意一副牌。删光也能从「预组乐队」重新加入。中途换曲风会先询问是否从草稿中移除不合适的牌。
- **个人资料** 点首页右上角的头像，查看最近六场战绩。打完一场可在结算页看双方的牌组，选一副带回去改。
- **唱片行** 两套四人造型和一副卡背可以用随附的十张票根兑换。全卡池开放，兑换记录保存在本机，没有真实付款。

| 演出前 | 登台后 |
| --- | --- |
| ![组建一支乐队](Art/preview/collection.webp) | ![同台演出](Art/preview/stage.webp) |
| ![挑选造型](Art/preview/shop.webp) | ![绝杀](Art/preview/finale.webp) |

![收录机锁定对手](Art/preview/tuner.webp)

## 四种曲风

乐手印在票根上，唱片从纸套里露出黑胶。牌表把费用印在票根或黑胶上。右侧的花、闪电、声波和音符表示曲风，菱形表示中立。

每副 18 张，同名牌最多两张。64 张通用牌，四种曲风各有 6 张专属牌，共 88 张。每位主唱可以用通用牌和本曲风的牌，在自己的第四回合选一次技能升级。

| 主唱 | 曲风 | 两种升级 | 可以试的乐队 |
| --- | --- | --- | --- |
| 小满 | 流行 | 海选、应援 | 一起跳、满天星 |
| 毛豆 | 爵士 | 摇摆、即兴 | 散场以后、好运俱乐部 |
| 阿酷 | 电子 | 采样、混音 | 深夜电台、回声室 |
| 霜姐 | 摇滚 | 强音、砸场 | 压轴登场、摔吉他 |

点击手里的乐手默认排在最右边。拖到乐手之间或两端可以选位置。满员时最早登台的先谢幕，换位不改变先后。花拍子直接点台上的乐手，他唱完就谢幕。被旁边的乐手或唱片带着唱，还能继续留在台上。唱片放完即离场。

开局先后手分别有两拍和三拍，之后各自每轮多一拍，最多五拍。双方都可以换掉不想要的起手牌。每人从第二回合开始抽两张。主唱每回合可以用一次技能。

## 开发与运行

在仓库根目录工作。Godot 4.8 .NET、.NET 10 SDK 和 Python 3.12+ 即可构建源码。编辑器使用 [Game/project.godot](Game/project.godot)，纯 C# 项目在 [Tour.slnx](Tour.slnx)。首次构建会使用编辑器目录下的 Godot NuGet 包。现成的游戏资源已在工程中，只有重新切图才需要 Node.js。

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_mono_win64_console.exe'
python Tools/check.py $godot
& $godot --path Game -- --demo
```

`--demo` 在本机自动打一场，结束即退出。去掉 `-- --demo` 可进入主界面，客户端会连接 [Content/online.json](Content/online.json) 配置的服务。加 `-- --profile 2` 使用单独的玩家档案。测试脚本使用临时档案和回环服务器。

| 入口 | 主要职责 |
| --- | --- |
| [Rules](Rules) | 纯 C# 对局、合法行动、发牌、效果和计分 |
| [Shared](Shared) | 内容目录、按座位投影和线上协议 |
| [Client](Client) | 训练、陪练、教程、匹配会话、组牌、档案和穿戴 |
| [Server/Matches](Server/Matches) | 匹配、权威房间、时限、重连与结算 |
| [Server/Host](Server/Host) | Kestrel、WebSocket、运行配置、时钟、内容切换和指标 |
| [Game/Adapters](Game/Adapters) | Godot C# 入口、输入转换、可见数据和传输 |
| [Game/shell](Game/shell)、[presentation](Game/presentation)、[ui](Game/ui) | GDScript 导航、排版、音频、动画、控件和手势 |
| [Content/shared](Content/shared)、[Content/client](Content/client) | 两端共用的数据与仅客户端使用的数据 |
| [Tests](Tests)、[Game/test](Game/test)、[Tools](Tools) | 规则和协议、实际游戏界面回归、构建、内容发布与交付 |

## 测试与打包

```powershell
dotnet run --project Tests -c Release
python Tools/check.py $godot --verify
python Tools/check.py $godot --release
```

第一条只跑 C#。`--verify` 还会导入资源，执行双语输入、画面、音频、存档、热更新、部署和本机 WSS 检查。`--desktop` 使用真实显卡并补跑两套双客户端流程。Windows 上安装匹配的 Godot .NET 导出模板后，`--release` 会完成桌面验证、正式导出和成品演示，再生成三个包。`dist/Windows` 每次导出都整目录重新生成。需要持久保留的热更新测试请用单独解压的副本。详见[回归与性能](Docs/回归.md)。

| 生成文件 | 用途 |
| --- | --- |
| `dist/再来一首-Windows.zip` | 玩家端，含 .NET 运行时、基础内容与许可 |
| `dist/再来一首-Ubuntu.tar.gz` | 独立对战服，只需 ASP.NET Core 10 运行时和 systemd，私钥另行准备 |
| `dist/再来一首-Godot源码.zip` | 完整可编辑源码、原画、配置、测试和文档 |

只构建服务包时运行 `python Tools/dedicated.py`。服务器独立运行，见[部署说明](Server/部署.md)。联机房间保存在单进程内，异常退出会中断未完成的对局。当前是访客对战，票根与穿戴记录保存在本机。

## 玩家数据

Windows 使用 `%APPDATA%\OneMoreSongMixtape`。`player.json` 保存偏好、乐队、造型、票根、最近战绩和未完成的排练。`seat.json` 只保存短时联机重连凭证，不随玩家记录或工程分发。编号档使用 `player-2.json`、`seat-2.json` 等文件。仅使用当前格式，不转换早期存档。

继续排练会还原牌桌，撤回只覆盖本次进入后产生的操作。切换到不同的结算规则后，本机排练和战绩从新规则开始，仍然合法的自组乐队可以继续使用。改颜色、陪练权重、文案或速度不会清空战绩。

[许可证](Legal)涵盖引擎、运行时、第三方库和字体。
