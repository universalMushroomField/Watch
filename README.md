# Watch

[2026开源游戏开发大赛](https://2026gamejam.osgame.org/) 参赛作品。一款卡牌肉鸽游戏，核心机制是 **序列**：资源限制不是费用，而是出牌的顺序——攻防牌按顺序堆叠成序列，特殊牌消耗序列片段来触发效果。

## 当前状态

| 系统 | 状态 | 代码位置 | 文档 |
| --- | --- | --- | --- |
| 地图与崩解度 | 已实现，可运行 | `map/` | [docs/地图系统.md](docs/地图系统.md) |
| 战斗（序列、牌堆、效果） | 核心规则已实现，`base_fight.tscn` 可单独运行，未接入地图 | `cards/` `effect/` `fight/` | [docs/战斗系统.md](docs/战斗系统.md) |
| 敌人 | 机制已实现（状态机 + 意图），内容未设计 | `character/` | [docs/敌人与Boss.md](docs/敌人与Boss.md) |
| 商店 | 数据结构已定义，UI 与结算未接入 | `map/content/` | [docs/商店系统.md](docs/商店系统.md) |
| 事件 | 数据结构已定义，3 个示例事件，UI 未接入 | `map/content/` `map/res/data/events/` | [docs/事件系统.md](docs/事件系统.md) |
| 收集品 | 局内原型，未进入存档 | `collections/` | [docs/收集品与局外养成.md](docs/收集品与局外养成.md) |
| 藏品图标 2D 化 | 模板与回归测试已实现，3 个图标，未接入界面 | `collections/templates/` `collections/tests/` | [docs/模型2D化.md](docs/模型2D化.md) |
| 局外养成与存档 | 已实现：局外档案 + 自动/手动单局栏位（收集品除外） | `save/` `settings/` | [docs/存档与设置.md](docs/存档与设置.md) |
| 主题与叙事 | 文案草案（六个极端度阶段、三个 Boss） | — | [docs/主题与叙事.md](docs/主题与叙事.md) |

美术、音效、文案与数值的缺口汇总在 [docs/资源需求.md](docs/资源需求.md)；现在每个数是多少、在哪改、有没有生效，查 [docs/数值表.md](docs/数值表.md)。

## 待办事项

> 协作者请按照 [IDEA.md](IDEA.md) 的记载完成如下事项。完成一项就把 `[ ]` 改成 `[x]`，并在后面注明分支。

### 代码

* [x] 卡牌、序列与基础战斗逻辑（`cards/`，原型可运行） <- XiaoMuSWW
* [x] 地图系统，包括事件、战斗等节点与崩解度机制 <- chen-craftm,之后XiaoMuSWW全面优化
* [ ] 战斗接入地图（`RunState.fight_system` 已留入口）
* [ ] 三幕结构与 Boss 顺序随机（见 `docs/地图系统.md`）
* [ ] 战斗胜负结算与活性晶珀奖励
* [ ] 商店 UI 与结算
* [ ] 事件 UI 与卡组类结算
* [ ] 收集品系统 <- 宇宙霸主（XiaoMuSWW）在此，见开发分支 develop_usomf
* [ ] 人物系统设计 <- 宇宙霸主（XiaoMuSWW）在此，见开发分支 develop_usomf
* [ ] 敌人设计（血量、行为表、数值）<- 宇宙霸主（XiaoMuSWW）——在此，见开发分支 develop_usomf
* [x] 局外养成与存档（局外档案 + 自动/手动单局栏位，收集品除外） <- feature/save-settings-seed
* [ ] 后续事项待补充

### 剧情

emm....少女折寿中

### 美术

emm....少女折寿中

## 环境

- Godot **4.7**（`Forward Plus`，已启用 .NET / C# 程序集 `Watch`）。
- 脚本以 GDScript 为主。
- 用 Godot 编辑器打开 `project.godot` 即可运行。

## 目录结构

| 路径 | 说明 |
| --- | --- |
| `cards/` | 卡牌、卡组、序列与卡牌 UI |
| `character/` | 角色、敌人、行动状态与血条 |
| `effect/` | 卡牌效果资源（伤害、护甲、抽牌、伤害抵消） |
| `fight/` | 战斗场景、战斗阶段与效果结算 |
| `map/` | 地图生成、节点、内容资源与地图界面 |
| `run/` | 单局状态（种子、配置、生命、活性晶珀） |
| `shop/` | 商店条目与库存数据 |
| `collections/` | 藏品数据、卡面与 2D 化图标模板（`templates/`）、回归测试（`tests/`） |
| `collectibles/` | 协作者提供的 3D 模型与贴图源文件，供 `collections/templates/` 的 2D 化图标取景 |
| `public/` | 全局基础色板 `color_base.tres` 与运行时取色入口 `scripts/art_palette.gd` |
| `components/` | 通用组件（网格生成、种子生成、地形噪声） |
| `ui/` | 开始菜单、设置、确认弹窗、字体、主题、界面文案（`ui/text/`）与图标（`public/ui/`） |
| `shaders/` | 通用着色器与光照 |
| `docs/` | 设计文档、协作与命名规范 |
| `project.godot` | Godot 项目配置 |

## 调色板

全局基础色板是 `public/color_base.tres`（Godot `ColorPalette`），共 45 色。地图在运行时按索引取色，界面主题和场景保存对应的色值。改色请保留索引顺序，并同步更新界面与编辑器预览色。

地图的底模、粒子雾、平行光、背景板、地点小球、折线与标签状态色都按**色板下标**取色：语义到下标集中在 `public/scripts/art_palette.gd`（`ArtPalette`），场景与脚本里的色值只是编辑器预览。重排色板时需要同步迁移取色索引。

改完跑一次检查：

```bash
godot --headless --path . -s res://public/tests/art_palette_test.gd
```

检查确认色板包含 45 个互不重复的全不透明颜色。界面面板、文字和交互状态采用同一张基础色板。

## 文档

开工前请先读一遍**Git协作指南**与**Godot项目命名规则**，两者是本仓库的强制约定。设计文档按子系统分册，改机制时同步改对应分册。

| 文档 | 内容 |
| --- | --- |
| [docs/Git协作指南.md](docs/Git协作指南.md) | **分支结构、提交规范、冲突处理与 Pull Request 流程** |
| [docs/Godot项目命名规则.md](docs/Godot项目命名规则.md) | **文件目录、场景节点、脚本标识符与重命名约定** |
| [IDEA.md](IDEA.md) | 八个机制方向，每个一到三句，链接到分册 |
| [docs/战斗系统.md](docs/战斗系统.md) | 术语对照、序列规则、卡牌数据、牌堆、格挡、效果系统、回合流程 |
| [docs/敌人与Boss.md](docs/敌人与Boss.md) | 敌人状态机、小怪与 Boss 设计草案、设计缺口 |
| [docs/地图系统.md](docs/地图系统.md) | 六边形节点网络、幕与 Boss、崩解度、节点类型、渲染与调试 |
| [docs/商店系统.md](docs/商店系统.md) | 商店服务、活性晶珀来源、商人台词需求 |
| [docs/事件系统.md](docs/事件系统.md) | 六类事件、结算数据、与卡组的耦合缺口 |
| [docs/收集品与局外养成.md](docs/收集品与局外养成.md) | 收集品数据与触发点、局外评价与解锁 |
| [docs/存档与设置.md](docs/存档与设置.md) | 局外档案与自动/手动栏位、种子规则、设置键、暂停与自动存档 |
| [docs/模型2D化.md](docs/模型2D化.md) | 3D 模型渲染成 sprite 的两场景结构、取景标定、新增步骤与回流测试 |
| [docs/主题与叙事.md](docs/主题与叙事.md) | 世界设定、智慧个体、六个极端度阶段 |
| [docs/资源需求.md](docs/资源需求.md) | 文案、美术、音效、数值需求与阻塞项 |
| [docs/数值表.md](docs/数值表.md) | 各项当前值、生效位置、目标值，以及配了但不生效的项 |

## 字体与致谢

游戏界面与地图地点标签默认使用 [Fusion Pixel Font（缝合像素字体）](https://github.com/TakWolf/fusion-pixel-font)，采用 [2026.11.10 发行版](https://github.com/TakWolf/fusion-pixel-font/releases/tag/2026.11.10)的 12 px 比例简体中文 OTF。字体按 [SIL Open Font License 1.1](public/fonts/LICENSE-OFL) 随项目分发。

感谢 TakWolf 和 Fusion Pixel Font 的贡献者维护这套开源字体。

## 许可证

本仓库按内容适用不同的许可：

- **代码和技术文件**适用 [Apache License 2.0](LICENSE)，包括脚本、着色器、构建配置、场景的程序逻辑及技术文档。遵守许可条款即可修改、分发和商业使用这些内容。
- **原创素材**适用 CC BY 4.0，遵守署名条件即可复制、改编、分发及商用。素材目录、内嵌资产和署名示例见[素材权利声明](LICENSE-ASSETS.md)。
- **第三方资源**适用各自的许可。随仓库分发的 Fusion Pixel Font 适用 [SIL Open Font License 1.1](public/fonts/LICENSE-OFL)。

如果要分发含有原创素材的游戏构建，须同时满足代码许可和素材授权。
