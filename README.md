# 再来一首！

两位主唱共用一座四人舞台。请乐手登台，挑一个能接上下一句的位置。你留下的搭档，对方也能点来唱。先收满 80 颗心的一方赢。

[服务器部署](Server/部署.md) · [改牌和换素材](改牌.md) · [界面约定](Art/界面约定.md) · [舞台美术](Art/舞台美术.md)

![海边主舞台](Art/preview/home.webp)

## 在 Ubuntu 上更新

已有 `encore.service` 的服务器，在 `main` 工作区执行下面两行。更新会重启对战服务，请先结束测试对局。

```sh
git pull --ff-only
python3 Tools/dedicated.py --install
```

首次装服请先看[部署说明](Server/部署.md)。可使用与本次客户端匹配的私钥，也可在服务器生成新的身份，再把公开证书发给客户端。仓库不含私钥。

当前默认使用标准版。部署脚本也支持 [Godot 4.8 .NET 版和服务端 C#](Server/部署.md#使用-net-版开服)，更新时会保留已安装的版本。

## 试玩

完整解压 `再来一首-Windows.zip`，打开 `再来一首！.exe`。客户端启动后会自动连线。测试服由主办者独立部署，暂时连不上也能在本机玩。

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

乐手是方形海报，唱片从纸套里露出黑胶。牌表中，麦克风代表乐手，黑胶代表唱片。另一个标记表示曲风，中立牌用菱形。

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

使用 [Godot 4.8](https://godotengine.org/download/archive/4.8-stable/) 打开 [Game/project.godot](Game/project.godot)。客户端和无窗口服务器共用 GDScript 规则。Windows 客户端不需要 .NET。标题、收录机、演出和结算的动效均由 Godot 直接绘制。两首原创器乐在菜单和演出之间连续播放。

| 层 | 入口 | 负责 |
| --- | --- | --- |
| 内容 | [Game/content](Game/content) | 读取、验证和索引 JSON，生成规则指纹，解析本地图片和声音 |
| 对局 | [Game/core](Game/core) | 发牌、合法动作、站位、效果、电脑决策和可重演记录，无场景依赖 |
| 通信 | [Game/net](Game/net) | 消息编解码、WebSocket、随启动连接、匹配与重连 |
| 专用服务器 | [Game/server](Game/server) | 接入、认证入口、队列、房间时钟、每个座位能看见的内容 |
| 客户端流程 | [Game/app](Game/app) | 本地对战、联机演出、首次彩排、存档、装扮和声音 |
| 表现 | [Game/ui](Game/ui) | 选牌、组牌、舞台、手势、结算、唱片行 |
| 验证与发行 | [Game/test](Game/test) 和 [Tools](Tools) | 规则断言、实机输入、双端测试、对局统计、打包 |

`Boot.make_transport` 和 `Boot.get_identity` 是启动前可替换的连接和身份入口，默认用 WebSocket 和访客。服务器的 `Lobby` 可注入身份校验器。当前没有接入 Steam、云游戏账号、支付或排位后台。房间和队列保存在单个进程内，服务重启会结束当前对局。

### 本地运行与打包

从工程根目录执行。下例为 PowerShell，`$godot` 换成本机的 Godot 4.8 控制台程序。Python 脚本使用 Python 3.11 或更高版本。先装好相同版本的 Windows 导出模板。

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
python Tools/check.py "$godot" --export
python Tools/release.py all
```

检查脚本在本机回环地址启动独立服务器和两个客户端。加上 `--tls Private/identity` 可使用测试证书。`--export` 会生成 `Win/再来一首！.exe`，在 Windows 上启动成品检查握手、独立存档和完整演出。默认不跑胜率模拟。以前的[对局实验](Report/实验.md)和[落位示例](试玩复盘.html)仅作开发参考。

`Tools/release.py` 生成玩家 ZIP 和源码 ZIP。默认保留本地 `Win/data` 里的现有试验配置，ZIP 始终取工程配置。若要主动刷新本地表，执行 `python Tools/release.py stage --refresh-data`。服务器单独按[部署说明](Server/部署.md)构建。**含私钥的 Private 目录只交给服务器管理员。**

```powershell
python Tools/pair.py "$godot" --tls Private/identity --out lab/pair
python Tools/pair.py "$godot" --tls Private/identity --resign --out lab/resign
```

这两次测试会打开两个独立的图形客户端，分别覆盖打完一场、断线重入与提前谢幕。测试需要图形环境。直接在编辑器运行游戏时使用正式的客户端配置。

### 存档

Windows 数据目录为 `%APPDATA%\OneMoreSongMixtape`。首启会尝试从 `tonight.json` 导入仍符合规则的旧乐队和偏好。原文件保留。`tour.json` 保留一份 `.bak` 备份，排练进度和最近六次战绩按规则指纹保存。旧对局会转为战绩摘要，旁观局不计入。`session.json` 只用于恢复在线座位，请勿随日志或工程分发。

[许可证](Legal)涵盖引擎、第三方库和字体。
