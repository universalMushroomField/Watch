<a href="https://2026gamejam.osgame.org/"><img src="https://atompie.osgame.org/api/v1/promotions/9/revisions/14/image?file_id=2963" alt="2026 开源游戏开发大赛" width="100%" /></a>

# 阈值守望 · Watch

![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?style=for-the-badge)
[![代码许可 AGPL-3.0-only](https://img.shields.io/badge/License-AGPL--3.0--only-527A35?style=for-the-badge)](LICENSE)
[![原创资产 CC BY 4.0](https://img.shields.io/badge/Assets-CC%20BY%204.0-647B36?style=for-the-badge)](LICENSES/CC-BY-4.0.txt)

## 游戏介绍

《阈值守望》是一款以「序列」为核心资源的卡牌肉鸽。每回合抽牌后，玩家把攻/守牌按顺序压入序列，特殊牌消耗或改写序列片段来触发效果；出牌顺序本身就是资源规划。玩家在持续崩解的两幕地图上选择路线，在战斗、商店与事件之间调整卡组，最终迎战每局顺序随机的两位 Boss。

## 操作说明

1. **启动方式（Windows 10 / 11）**：从 AtomGit 仓库的「发行版」下载 `Watch-Windows-x64.zip`，完整解压到空目录后双击 `Watch.exe`。不要直接在压缩包内运行；若 Windows 提示未知发布者，可选择「更多信息 → 仍要运行」。
2. **退出方式**：在主菜单点击「退出游戏」并确认；局内先按 `Esc` 打开暂停菜单，可继续游戏、进入设置或返回主菜单。

| 场景 | 动作 | 鼠标 / 键盘 |
| --- | --- | --- |
| 地图 | 前往节点 | 左键点击可前往的地点 |
| 地图 | 旋转视角 | 按住右键拖动 |
| 地图 | 放大 | 滚轮向上 |
| 地图 | 复位缩放 | 滚轮向下 |
| 地图 | 平移视角 | 放大后按住左键拖动 |
| 战斗 | 出牌 | 按住左键拖拽手牌；目标牌拖到敌人身上，非目标牌拖到出牌区，松开确认 |
| 战斗 | 选择序列起点 | 左键点击序列栏中的符号；点击「取消」撤销 |
| 战斗 | 结束回合 | 左键点击「结束回合」 |
| 战斗 | 查看牌堆 / 藏品 | 左键点击抽牌堆、弃牌堆、除外堆或藏品栏图标 |
| 全局 | 暂停 / 返回 | `Esc` 打开或关闭暂停菜单；主菜单「退出游戏」退出 |
| 界面 | 键盘导航 | `Tab` / `Shift+Tab` 切换焦点，`Enter` / `Space` 确认，`Esc` 关闭弹窗 |
| 手柄 | — | 当前版本暂不支持手柄 |

## 开源协议

| 范围 | 适用许可 | 署名 |
| --- | --- | --- |
| 项目原创代码（GDScript、着色器、场景程序逻辑、测试、构建配置与技术文档） | [AGPL-3.0-only](LICENSE) | 《阈值守望》项目贡献者 |
| 团队原创非代码资产（美术、3D 模型、音频、文案、色板、关卡数据） | [CC BY 4.0](LICENSES/CC-BY-4.0.txt) | 《阈值守望》项目贡献者及协作者；再利用时保留署名、[项目来源](https://github.com/universalMushroomField/Watch)与许可链接，并注明是否修改 |

## 第三方素材与组件

- **第三方素材使用比例**：约 0%（游戏内美术、模型、音频和文案均由团队原创或协作者授权；仅引擎与字体为第三方组件）。

| 素材或组件 | 作者与来源链接 | 许可证或授权依据 | 使用位置及修改 |
| --- | --- | --- | --- |
| Godot Engine 4.7（.NET/Mono 构建） | [Godot Engine contributors](https://github.com/godotengine/godot) | [MIT](LICENSES/MIT-Godot-Engine.txt) | 游戏运行时与编辑器；未修改引擎源码 |
| Fusion Pixel Font 12px 比例简体中文（2026.11.10） | [TakWolf / Fusion Pixel Font](https://github.com/TakWolf/fusion-pixel-font) | [SIL OFL 1.1](LICENSES/OFL-1.1-Fusion-Pixel-Font.txt) | 界面与地图文字；未修改字形，随项目分发完整许可与版权声明 |

## AIGC 声明

| 工具或模型 | 生成或辅助的内容 | 人工修改与核对 |
| --- | --- | --- |
| DeepSeek（DeepSeek Harness） | 辅助编写 GDScript、着色器、测试与文档草稿 | 开发者逐项审阅；运行 Godot headless 测试、实机截图与交互验证后才合并 |
| OpenAI Codex | 辅助仓库整理、文档草稿与代码审查 | 人工核对变更并运行相关测试；未直接用于生成最终美术或音频 |

本作品未使用生成式 AI 直接生成游戏美术或音频；AI 仅用于代码与文档辅助，最终内容由团队确认。

## 当前状态

| 系统 | 状态 | 代码位置 | 文档 |
| --- | --- | --- | --- |
| 设计提案 | 由提案 docx 整理，含主题、敌人、经济、事件、地图与机制 | — | [docs/设计提案.md](docs/设计提案.md) |
| 地图与极端度 | 已实现：两幕、Boss 顺序随机、极端度阶段与枢纽 | `map/` | [docs/地图系统.md](docs/地图系统.md) |
| 战斗（序列、牌堆、效果） | 已接入地图：战斗、胜利结算与奖励可运行 | `cards/` `effect/` `fight/` | [docs/战斗系统.md](docs/战斗系统.md) |
| 卡牌界面 | 128×192 长方形卡面；手牌、牌堆、奖励预览与三选一共用 | `cards/` `ui/rewards/` | [docs/战斗系统.md](docs/战斗系统.md) |
| 敌人 | 三种小怪已接入；两个 Boss 仅有基础场景与数值，专属行动待接入 | `character/` `fight/` | [enemys/README.md](enemys/README.md) |
| 商店 | 已实现：卡牌/收藏品、刷新、恢复、销毁与三档涨价 | `shop/` `ui/gui_map/content/shop.tscn` | [docs/商店系统.md](docs/商店系统.md) |
| 事件 | 六类提案事件已接入，卡牌选择复用三选一弹窗 | `map/content/` `map/res/data/events/` | [docs/事件系统.md](docs/事件系统.md) |
| 收集品 | 局内已接入战斗与奖励结算，不进入单局存档 | `collections/` | [docs/收集品与局外养成.md](docs/收集品与局外养成.md) |
| 藏品图标 2D 化 | 模板与回归测试已实现，3 个图标，未接入界面 | `collections/templates/` `collections/tests/` | [docs/模型2D化.md](docs/模型2D化.md) |
| 局外养成与存档 | 已实现：局外档案 + 唯一自动单局（收集品除外） | `save/` `settings/` | [docs/存档与设置.md](docs/存档与设置.md) |
| 引导关 | 已实现：手写教学地图 + 9 步引导，首次开局自动进入，可重玩可跳过 | `tutorial/` | [docs/引导关.md](docs/引导关.md) |

美术、音效、文案与数值的缺口汇总在 [docs/资源需求.md](docs/资源需求.md)；现在每个数是多少、在哪改、有没有生效，查 [docs/数值表.md](docs/数值表.md)。

## 待办事项

> 协作者请按照 [IDEA.md](IDEA.md) 的记载完成如下事项。完成一项就把 `[ ]` 改成 `[x]`，并在后面注明分支。

### 代码

* [x] 卡牌、序列与基础战斗逻辑（`cards/`，原型可运行） <- XiaoMuSWW
* [x] 地图系统，包括事件、战斗等节点与崩解度机制 <- chen-craftm,之后XiaoMuSWW全面优化
* [x] 战斗接入地图（`RunState.fight_system` 与地图战斗节点）
* [x] 两幕结构与 Boss 顺序随机（见 `docs/地图系统.md`）
* [x] 战斗胜负结算与活性晶珀奖励
* [x] 商店 UI 与结算（卡牌/收藏品、刷新、恢复、销毁）
* [x] 事件 UI 与卡组类结算（六类提案事件 + 卡牌三选一弹窗）
* [x] 收集品系统（局内；进入存档待补）
* [ ] 人物系统设计（游击员 陆已实现，更多角色待定）<- 宇宙霸主（XiaoMuSWW）在此，见开发分支 develop_usomf
* [x] 敌人设计（三种小怪已接入，两个 Boss 有基础场景与数值；首领专属行动待补）<- 宇宙霸主（XiaoMuSWW）——在此，见开发分支 develop_usomf
* [x] 局外养成与存档（局外档案 + 唯一自动单局，收集品除外） <- feature/save-settings-seed
* [ ] 后续事项待补充

### 剧情

世界观与主题草案见 [docs/设计提案.md](docs/设计提案.md)；角色与事件文案仍在扩充。

### 美术

美术资源与优先级见 [docs/资源需求.md](docs/资源需求.md)；现有占位素材可直接替换。

## 环境

- Godot **4.7**（`Forward Plus`，已启用 .NET / C# 程序集 `Watch`）。
- 脚本以 GDScript 为主。
- 用 Godot 编辑器打开 `project.godot` 即可运行。

## 目录结构

| 路径 | 说明 |
| --- | --- |
| `cards/` | 卡牌数据、卡组、序列、卡面与卡牌界面 |
| `character/` | 角色、敌人、行动状态与血条 |
| `effect/` | 卡牌效果资源（伤害、护甲、抽牌、伤害抵消） |
| `fight/` | 战斗场景、战斗阶段、遭遇与效果结算 |
| `map/` | 地图生成、节点、内容资源与地图界面 |
| `run/` | 单局状态（种子、配置、生命、活性晶珀） |
| `shop/` | 商店配置、旧库存数据与商店界面逻辑 |
| `collections/` | 收藏品数据、卡面与 2D 化图标模板（`templates/`）、回归测试（`tests/`） |
| `collectibles/` | 协作者提供的 3D 模型与贴图源文件，供 `collections/templates/` 的 2D 化图标取景 |
| `save/` `settings/` | 局外档案、单局栏位与设置 |
| `public/` | 全局色板、字体、图标、区域背景与运行时取色入口 |
| `components/` | 通用组件（网格生成、种子生成、地形噪声） |
| `ui/` | 开始菜单、设置、战斗/地图界面、奖励结算与弹窗 |
| `docs/` | 设计提案、子系统分册、协作与命名规范 |
| `project.godot` | Godot 项目配置 |

## 调色板

全局基础色板是 `public/color_base.tres`（Godot `ColorPalette`），共 45 色。地图在运行时按索引取色，界面主题和场景保存对应的色值。改色请保留索引顺序，并同步更新界面与编辑器预览色。

地图的底模、粒子雾、平行光、背景板、地点小球、折线与标签状态色都按**色板下标**取色：语义到下标集中在 `public/scripts/art_palette.gd`（`ArtPalette`），场景与脚本里的色值只是编辑器预览。重排色板时需要同步迁移取色索引。

改完跑一次检查：

```bash
godot --headless --path . -s res://public/tests/art_palette_test.gd
```

检查确认色板包含 45 个互不重复的全不透明颜色。界面面板、文字和交互状态采用同一张基础色板。

浏览器色板工具：

- [色板编辑器](public/palette.html)：编辑色系/色阶，导出 `.tres` 或独立 HTML。
- [色板映射测试](public/palette_test.html)：载入 `.tres` 与图像，按 OKLab 最近色映射并导出 PNG。
- 使用说明见 [docs/色板工具.md](docs/色板工具.md)。

## 文档

开工前请先读一遍**Git协作指南**与**Godot项目命名规则**，两者是本仓库的强制约定。设计主文档见[设计提案](docs/设计提案.md)，其余分册记录实现细节；改机制时同步改对应分册。

| 文档 | 内容 |
| --- | --- |
| [docs/设计提案.md](docs/设计提案.md) | **主设计文档**：主题、敌人、经济、事件、地图与核心机制 |
| [docs/Git协作指南.md](docs/Git协作指南.md) | **分支结构、提交规范、冲突处理与 Pull Request 流程** |
| [docs/Godot项目命名规则.md](docs/Godot项目命名规则.md) | **文件目录、场景节点、脚本标识符与重命名约定** |
| [IDEA.md](IDEA.md) | 八个机制方向，每个一到三句，链接到分册 |
| [docs/战斗系统.md](docs/战斗系统.md) | 术语对照、序列规则、卡牌数据与卡面、牌堆、格挡、效果系统、回合流程 |
| [docs/卡牌等级.md](docs/卡牌等级.md) | 1–3 级档位表、出现概率 55/35/10、商店档位定价、支援与事件升级入口、存档 v4 |
| [enemys/README.md](enemys/README.md) | 敌人状态机、小怪与 Boss 行动、数值与设计缺口 |
| [docs/地图系统.md](docs/地图系统.md) | 六边形节点网络、两幕与 Boss、极端度、节点类型、渲染与调试 |
| [docs/商店系统.md](docs/商店系统.md) | 商店售卖、刷新、恢复/销毁服务、三档涨价与配置资源 |
| [docs/事件系统.md](docs/事件系统.md) | 六类提案事件、卡牌选择与数值 |
| [docs/收集品与局外养成.md](docs/收集品与局外养成.md) | 收集品数据与触发点、局外评价与解锁 |
| [docs/存档与设置.md](docs/存档与设置.md) | 局外档案与唯一单局、种子规则、设置键、暂停与进入节点前自动存档 |
| [docs/引导关.md](docs/引导关.md) | 教学地图、9 步流程与锁定规则、不写档、高亮与文案 |
| [docs/模型2D化.md](docs/模型2D化.md) | 3D 模型渲染成 sprite 的两场景结构、取景标定、新增步骤与回流测试 |
| [docs/色板工具.md](docs/色板工具.md) | 色板编辑器、OKLab 映射测试页、导出流程与色板下标注意事项 |
| [docs/资源需求.md](docs/资源需求.md) | 文案、美术、音效、数值需求与阻塞项 |
| [docs/数值表.md](docs/数值表.md) | 各项当前值、生效位置、目标值，以及配了但不生效的项 |

## 字体与致谢

游戏界面与地图地点标签默认使用 [Fusion Pixel Font（缝合像素字体）](https://github.com/TakWolf/fusion-pixel-font)，采用 [2026.11.10 发行版](https://github.com/TakWolf/fusion-pixel-font/releases/tag/2026.11.10)的 12 px 比例简体中文 OTF。字体按 [SIL Open Font License 1.1](LICENSES/OFL-1.1-Fusion-Pixel-Font.txt) 随项目分发。

感谢 TakWolf 和 Fusion Pixel Font 的贡献者维护这套开源字体。
