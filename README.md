# 再来一首！

从手里挑个主唱，在台上找个搭档。唱完，搭档归你，主唱留给对手一首。每人唱七首，爱心多的赢。

![对阵阿酷，66 比 57。双方都剩最后一首。](Report/Frames/fork.webp)

**领先九颗心，最后一首怎么唱？** 首页选阿酷，点「看一局」里的「66 比 57，我来打」。试试让不同的主唱和小焰搭档，再看阿酷怎么接。

下载并解压 [源码包](https://github.com/Ieunn/card-game/archive/refs/heads/main.zip) 后，用浏览器打开 `试玩复盘.html` 就能对比几种结局，也能逐首看完六场对局。[新旧版对照实验](Report/实验.md) 里有选牌方式、比分和复现步骤。

## 运行

- Windows 成品解压后打开 `再来一首！.exe`。外部配置可选，放在同级 `data` 文件夹。
- 源码用 Godot 4.8 打开 `Game/project.godot`，按 F5。工程用 GDScript，没有 C# 依赖。日常开发无需安装 Node.js 或 Python。
- Windows 存档在 `%APPDATA%\OneMoreSongEncore\tonight.json`，保留最近六局和一局未完成的演出。与早期抢到 44 颗心的版本分开。
- `开唱` 开新局时轮流先唱。再打一遍同一手牌、重唱或读档保留先手。观战接手时如已有另一场未完成的演出，保留原来的续局位置。
- 带参数 `-- --demo` 会在独立的临时状态下播放默认示范，放完自动退出。测试和示范不会改玩家的存档。

## 代码

| 位置 | 负责的事 |
| --- | --- |
| `Game/data` | 乐手、效果、对手、节奏、中英文、混音和三场示范。详见 `改牌.md` |
| `Game/content` | 读表、检查配置、查找外部素材、生成卡面文字 |
| `Game/core/dealer.gd` | 发牌、交换搭档、补位、公开信息和存下的爱心 |
| `Game/core/song.gd`、`targets.gd` | 邀请顺序、中途选人、硬币和结算 |
| `Game/core/show.gd` | 快照、重打、记录选项、复原一场演出 |
| `Game/core/strategy.gd`、`arrangement.gd`、`forecast.gd` | 估计当下收益、乐手组合和对手下一步。只读公开局面和自己的手牌 |
| `Game/app` | 存档、声音、场景切换、播放与接手 |
| `Game/ui` | 卡面、指针、手牌位置、计分、观众反应、灯光和菜单 |
| `Game/test` | 规则、打牌、观战、复盘和对照实验。Windows 发行版不带测试代码 |

规则层可以无界面运行。每首歌从同一张桌面快照开始，按需停下选人，落定后再交换搭档。录像保存发牌信息和每次选择，回放时重算效果。电脑试牌用独立的随机数，不会提前消耗实战的硬币。

## 验证与打包

下面以 PowerShell 为例，在工程根目录运行。用自己的 Godot 4.8 可执行文件路径替换 `godot`。Windows 上可优先选控制台版。

```powershell
python Tools/check.py godot --games 1200
python Tools/check.py godot --games 300 --export
python Tools/release.py all
```

`check.py` 只依赖 Python 3 标准库。它先导入工程，再跑规则、三场示范、残局分支、六场实机记录和三次重打、拖放和快捷键、读档、观战、接手、单曲回放。`--export` 需要对应版本的 Windows x86_64 导出模板，导出目录为 `Win`。`release.py` 从工程表生成两个 ZIP，校验每个文件，保留 `Win/data` 里已有的个人修改。

原画和授权见 `Art`、`Legal`。切图工具 `Tools/pack.cjs` 和复盘页面生成器 `Report/build.cjs` 需要 Node.js 与 sharp。游戏图、声音、字体、离线复盘均已随包附上，无需重新生成。实验口径和复现命令见 `Report/实验.md`。
