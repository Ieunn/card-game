# 再来一首！

一款离线单机卡牌游戏。你和电脑轮流出牌，共用同一个舞台。也可以看两位电脑对阵，随时从小满这一侧接手。共 16 位常驻乐手、4 位嘉宾、3 位对手。对局、教程、图鉴、设置和回放都在本地运行。

## 从哪里开始

用 Godot 4.8 打开 [Game/project.godot](Game/project.godot)，等首次导入完成后按 F5。工程只用 GDScript，无插件、账号或服务器依赖。正式程序的按键见 [开始前.txt](开始前.txt)，改数字、卡池和文案见 [改牌.md](改牌.md)。

首页选“看一局”，点“看全场”能看小满对霜姐的实战记录。旁边的“11 比 10，我来打”从同一盘的第三首开始。打开 [试玩复盘.html](试玩复盘.html) 可以对照阿星和大声两种打法。没有在新规则上验证通过的回放不会出现在列表里。

## 代码怎么分

| 目录 | 职责 |
| --- | --- |
| `Game/data` | 规则、卡牌、语言、节奏和混音。`feature.json` 是一次真实输入的记录 |
| `Game/content` | `catalog.gd` 读表并代入数字，`validation.gd` 检查配置，`media.gd` 读取替换素材 |
| `Game/core` | `show.gd` 保存对局与回退点，`dealer.gd` 发牌，`song.gd` 逐个结算效果，`targets.gd` 计算邻居和条件，`strategy.gd` 选择出法 |
| `Game/app` | `boot.gd` 处理场景与菜单，`performance.gd` 安排电脑、玩家、回放和接手，`sound.gd` 管理声音，`profile.gd` 管理设置和记录 |
| `Game/ui` | 分开的手牌、舞台排布、拖拽与按键、嘉宾选择、计分、灯光和反馈组件 |
| `Game/assets` | 可直接导入的图片、音频和字体 |
| `Game/test` | 纯规则测试、批量模拟、实战复现和界面操作测试。导出时排除 |
| `Report` | 复盘页面、画面与对局样本。`node Report/build.cjs` 重新生成独立 HTML |
| `Art` | 原始美术和图集映射。可选的 `node Tools/pack.cjs` 需要 sharp，只在重切图集时使用 |
| `Legal` | Godot 引擎、依赖和字体的授权说明 |

规则层不访问界面或音频。`Show.begin` 从手牌序号和舞台位置开始，`Song` 生成事件。需要选择时停在 `prompt`，收到 `choose` 才继续。`Show.commit` 一次提交完整的歌，动画可以快放或跳过。结算在到达目标时停止，最后一次得分完整计入，所以有时会超过目标。

### 回放和存档

回放记录种子、开场方式、出牌位置和中途选择。每首开头保留一次牌桌与随机状态。重放同一手会得到相同结果，换一种出法可能使后面的随机事件发生变化。电脑只拿公开舞台、双方分数和自己的手牌试算。画面特效不消耗牌局的随机数。

进度存到 `user://tonight.json`，Windows 对应 `%APPDATA%\OneMoreSong`。未完的对局从最近一首开头接续。新版本会按对局规则分别保留进度。已有未完对局时，从观战接手不会覆盖它。启动加 `-- --demo` 会用临时资料播放精选实战，播完自动退出。若改变了玩法而旧实战失效，则改播一场随机对局。

### 扩充一张卡

优先在数据表里组合现有动作。若要加新的动作类型，需要同时改 `content/validation.gd`、`core/song.gd`、`core/strategy.gd` 和 `show.json` 对应的估值。只有在出现新表现时才需要动 `ui`。已有动作的结算语义改变时，同步更新规则版本和兼容检查，再重录精选对局。

## 验证和导出

以下命令在本目录执行，`godot` 代表你本机的 Godot 4.8 可执行文件，Windows 下可以换成带 `_console.exe` 的完整路径。可直接从编辑器运行或导出。命令行辅助脚本只需要 Python 3。

```powershell
python Tools/check.py godot --games 2400
python Tools/check.py godot --export
python Tools/release.py all
```

导出前安装相同版本的 Windows 模板。`--export` 会先运行测试，然后用工程中的 Windows Desktop 预设把资源嵌入 `Win/再来一首！.exe`。打包读取 `Game/data` 中的配置，已存在的 `Win/data` 自定义表不会被覆盖。源代码包中已包括游戏所需全部素材。

### 单独复查样本

```powershell
godot --headless --path Game --script res://test/suite.gd -- 2400
godot --headless --path Game --script res://test/duel.gd
godot --headless --path Game --script res://test/fork.gd
godot --headless --path Game --script res://test/balance.gd -- 800 groove 5 1200
godot --headless --path Game --script res://test/study.gd -- 400 1200 groove
godot --headless --path Game --fixed-fps 25 --script res://test/hands.gd
godot --headless --path Game --fixed-fps 25 --script res://test/roundtrip.gd
```

- `suite` 覆盖规则、配置、存档恢复、回退、局面不变量和回放。2400 局常规牌桌外，加测另外八种人数配置各 32 局。
- `duel` 检查 44 比 41 那一盘，`fork` 输出两种分支的实际登台次序。
- `balance` 比较是否额外奖励嘉宾，`study` 比较固定开场、随机开场和随机配对。数据保存在 `Report/evidence.json`。这是程序对局测量，不能当作玩家体验调查。
- `hands` 和 `roundtrip` 从按键、鼠标按下、移动和释放事件走到最终画面。去掉 `--headless` 可在 `lab/shots` 保存实机画面。
