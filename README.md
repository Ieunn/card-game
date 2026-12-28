# 再来一首！

两位主唱共用一座四人舞台。请乐手登台，挑一个能接上下一句的位置。你留下的搭档，对方也能点来唱。先收满 80 颗心的一方赢。

[工程结构](Server/技术选型.md) · [服务器部署](Server/部署.md) · [改牌和换素材](改牌.md) · [界面约定](Art/界面约定.md) · [舞台美术](Art/舞台美术.md)

![海边主舞台](Art/preview/home.webp)

## 在 Ubuntu 上更新

对战服是独立的 ASP.NET Core 10 进程。已有 `encore.service` 的机器，在仓库根目录执行以下命令。首次从 Godot 服务迁移，请在没有对局时操作。以后的程序升级会先暂停匹配，等旧对局结束。

```sh
sudo apt update
sudo apt install -y dotnet-sdk-10.0
git pull --ff-only origin main
if [ "$(git config --bool core.sparseCheckout)" = true ]; then git sparse-checkout add Rules; fi
python3 Tools/dedicated.py --install
```

SDK 和稀疏目录只需准备一次。升级保留 `/etc/encore` 下的配置和证书。新服务器先看[首次安装](Server/部署.md#首次安装)。仓库和默认服务器包都不含私钥。

## 试玩

完整解压 `再来一首-Windows.zip`，保留程序旁边的两个数据目录，打开 `再来一首！.exe`。客户端启动后会自动连线。测试服由主办者独立部署，暂时连不上也能在本机玩。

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

## 工程

客户端使用 [Godot 4.8 .NET](https://godotengine.org/download/archive/4.8-stable/)。界面、输入、声音和演出保留 GDScript，训练和联机引用同一个 [Encore.Rules](Rules/Encore.Rules.csproj)。Windows 发行包自带运行时。服务器运行时不需要 Godot。

| 位置 | 负责 |
| --- | --- |
| [Rules](Rules) | 读表、校验、发牌、合法动作、结算、重演、按座位生成可见信息 |
| [Server](Server) | WSS 接入、身份校验、匹配、房间、时钟、重连和版本切换 |
| [Game/Bridge](Game/Bridge) 和 [Game/Practice](Game/Practice) | Godot 类型转换、批量预览和陪练决策 |
| [Game/core](Game/core) 与 [Game/app](Game/app) | 对局编排、训练历史、组牌草稿、档案、教程和声音 |
| [Game/net](Game/net) 与 [Game/content](Game/content) | 自动连接、平台适配、客户端数据和资源切换 |
| [Game/ui](Game/ui) | 组牌、舞台、手势、动效、结算和唱片行 |
| [Tests](Tests)、[Game/test](Game/test) 和 [Tools](Tools) | 规则对照、房间协议、操作检查、内容发布和打包 |

[工程结构](Server/技术选型.md)说明了客户端与服务端的边界。Steam、云游戏身份和真实付款尚未接入。在线房间仅保存在进程内。异常退出或直接重启服务会丢失未完成的在线对局。

### 在本机编译

安装 .NET 10 SDK、Python 3.11 或更新版本和 Godot 4.8 .NET。以下 PowerShell 命令在仓库根目录执行，按本机路径设置 `$godot`。首次构建会优先使用编辑器目录随附的 NuGet 包。

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_mono_win64_console.exe'
python Tools/check.py "$godot" --build-only
& $godot --path Game
```

也可以打开 [Game/project.godot](Game/project.godot) 进入编辑器。直接运行游戏时会使用 [online.json](Game/data/online.json) 中配置的服务器。只验证规则和服务端时可以独立运行 `dotnet run --project Tests/Encore.Tests.csproj`。

### 检查与发行

在 Godot 模板管理器中安装匹配版本的 **.NET 导出模板**。在 Windows 上执行以下命令。

```powershell
python Tools/check.py "$godot" --export
python Tools/release.py all
```

检查会在本机启动临时服务和两个客户端。加上 `--tls Private/identity` 可以使用测试证书。导出后会启动成品，验证自动连接、独立存档和完整演出。默认不跑胜率模拟。已有[实验记录](Report/实验.md)和[落位示例](试玩复盘.html)可供参考。

`Tools/release.py` 生成玩家 ZIP 和源码 ZIP。程序旁的 `data_Encore_windows_x86_64` 包含 .NET 运行时和游戏程序集，必须一起分发。玩家 ZIP 使用工程原始数据，保留本地 `Win/data` 的改动。要覆盖本地基础表可执行 `python Tools/release.py stage --refresh-data`。使用了[内容热更新](改牌.md#如何更新)时，先切回 `base` 才会读取基础表。

要通过两个图形窗口测试匹配、断线重入和认输，执行以下命令。仅测试本机普通连接时，可以省略证书参数。

```powershell
python Tools/pair.py "$godot" --tls Private/identity --out lab/pair
python Tools/pair.py "$godot" --tls Private/identity --resign --out lab/resign
```

### 存档

Windows 数据目录为 `%APPDATA%\OneMoreSongMixtape`。首启会尝试从 `tonight.json` 导入旧乐队和偏好，原文件保留。`tour.json` 保留一份 `.bak` 备份，排练进度和最近六次战绩按规则指纹保存。旧对局会转为战绩摘要，旁观局不计入。

热更后暂时无法使用的自组乐队和已兑换外观会保存在档案里。切回兼容的版本后会重新显示。`session.json` 只用于恢复在线座位，请勿随日志或工程分发。

[许可证](Legal)涵盖引擎、.NET 运行时、第三方库和字体。
