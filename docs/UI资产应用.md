# UI 资产应用

> 资产来源：`public/ui/kit/`，由 `3def21f art: 新增 UI 套件 31 项` 引入。
> 切割表、九宫格边距和多态格位置见 `public/ui/kit/README.md` 与 `manifest.json`。
> 相关：`docs/地图系统.md`、`docs/收藏品设计.md`、`docs/战斗系统.md`

## 已接入

| 资产 | 应用位置 | 用法 |
| --- | --- | --- |
| `btn_primary.png` | 全局主题 | `main_theme.tres` 的 Button 四态 StyleBoxTexture |
| `btn_secondary.png` | 取消 / 返回类按钮 | `SecondaryButton` 主题变体 |
| `btn_danger.png` | 退出、返回主菜单 | `DangerButton` 主题变体 |
| `btn_ghost.png` | 关闭牌堆等轻量按钮 | `GhostButton` 主题变体 |
| `btn_endturn.png` | 战斗「结束回合」 | `fighting_gui.tscn` 三态 StyleBoxTexture |
| `panel_main.png` | 全局 PanelContainer | 主题面板 StyleBoxTexture；不覆盖普通 Panel/卡面 |
| `dialog.png` | 藏品/卡牌详情弹窗 | `acquisition_detail.gd` 动态 StyleBoxTexture |
| `cardslot.png` | 战斗奖励卡位 | `reward_button.tscn` 背景 |
| `map_icons.png` | 地图节点类型图标 | `map_location.gd` 的 AtlasTexture + Sprite3D；替换原单字 Label3D |
| `seq_symbols.png` | 战斗序列符号 | `sequence_selector.gd` 的 AtlasTexture 按钮图标 |
| `ic_close.png` | 牌堆关闭按钮 | `fighting_gui.gd` 动态 AtlasTexture |
| `ic_back.png` | 弹窗返回按钮 | `acquisition_detail.gd` 动态 AtlasTexture |
| `ic_piles.png` | 抽牌堆 / 弃牌堆 / 除外区 | `fighting_gui.gd` 动态 AtlasTexture |
| `ic_settings.png` | 主菜单、暂停菜单「设置」 | 两个菜单脚本动态 AtlasTexture |
| `slider_track.png` | 设置滑条轨道 | 全局主题 HSlider StyleBoxTexture |
| `slider_knob.png` | 设置滑条手柄 | 生成 `ui_small/slider_knob_small.png`（18×18）用于 HSlider 图标 |
| `toggle.png` | 设置开关 | 生成 `ui_small/toggle_small.png`（88×23，两态）用于 CheckButton |
| `checkbox.png` | 设置复选框 | 生成 `ui_small/checkbox_small.png`（36×18，两态）用于 CheckBox |

## 选中与悬停

全局 Button 的 `focus` 样式已清空，不再绘制黄色方形焦点框；商店/奖励/藏品的 hover glow 资源也改为空 StyleBox，只保留内容抬升/色偏。序列符号不再画方形描边，只用颜色提示选中与可用。引导遮罩只保留压暗和高亮洞，不画黄色框或金色覆盖层。

## 地图图标映射

`map_icons.png` 八格顺序固定，`MapLocation._icon_index()` 按下表映射：

| 格 | 类型 | MapNode.Type |
| --- | --- | --- |
| 0 | 战斗 | BATTLE |
| 1 | 首领 | BOSS |
| 2 | 精英 | ELITE |
| 3 | 事件 | EVENT |
| 4 | 枢纽 | HUB |
| 5 | 休息 | REST |
| 6 | 商店 | SHOP |
| 7 | 起点 | START |

图标用 `Sprite3D` billboard 朝向相机，`no_depth_test`、最近邻过滤；节点状态色仍通过
`modulate` 叠加，所以「可前往 / 已访问 / 当前」的颜色规则不变。

## 暂未接入

以下资产已导入但还没有对应控件，留给后续界面：

- `ap.png`：护甲条；
- `hp.png`：当前生命条只有 88×20，九宫格会压坏 960×149 的边框，暂用纯色 StyleBox，待放大生命条后接入；
- `cursor_1.png` / `cursor_2.png`：自定义光标；
- `guide_arrow.png` / `guide_corners.png`：引导高亮；
- `panel_sub.png`：次级面板 / 卡槽；
- `result_panel.png` / `result_stamp.png`：结算面板与评级印章；
- `seq_bar.png`：序列底板（当前序列用 HBox + 符号图标，避免拉伸后六格错位）；
- `stage_bar.png`：极端度六格条；
- `tab.png`：页签；
- `toast.png`：提示条。

新增控件接入时优先复用 `public/ui/main_theme.tres` 的四态 StyleBoxTexture，不要在每个场景重复写边距。
