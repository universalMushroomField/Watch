# UI 资产应用

> 资产来源：`public/ui/kit/` 的 fix 版本。旧版 UI 贴图已移除，代码只引用 `*_fix` 资源。
> fix 资产为低分辨率像素图，统一使用最近邻过滤，不烘焙 mipmap。

## 已接入

| 资产 | 尺寸/切法 | 应用位置 |
| --- | --- | --- |
| `btn_primary_fix.png` | 128×16，4 态 ×32×16 | 全局主按钮；`main_theme.tres` |
| `btn_secondary_fix.png` | 128×16，4 态 ×32×16 | 取消/返回按钮 |
| `btn_danger_fix.png` | 128×16，4 态 ×32×16 | 退出/返回主菜单 |
| `btn_ghost_fix.png` | 128×16，4 态 ×32×16 | 轻量关闭按钮 |
| `btn_endturn_fix.png` | 128×16，4 态 ×32×16 | 战斗「结束回合」 |
| `panel_main_fix.png` | 640×640 | 全局 PanelContainer |
| `dialog_fix.png` | 64×48 | 藏品/卡牌详情弹窗 |
| `cardslot_fix.png` | 32×48 | 战斗奖励卡位 |
| `hp_fix.png` | 64×16 | 生命条外框 |
| `guide_arrow_fix.png` | 32×32 | 玩家当前节点的向下指向箭头 |
| `map_icons_fix.png` | 1280×160，8 格 ×160×160 | 地图节点类型图标 |
| `seq_symbols_fix.png` | 64×16，4 格 ×16×16 | 序列符号 |
| `seq_bar_fix_3_frame.png` | 120×40，3 格 ×40×40 | 序列左端 / 中间 / 右端底图 |
| `single_seq_container_fix.png` | 32×32 | 单个序列符号容器 |
| `guide_corners_fix.png` | 576×48，12 帧 ×48×48 | 可前往节点的动态四角指引 |
| `cursors_fix.png` | 32×16，2 帧 ×16×16 | 全局像素光标：固定第一帧，显示为 32×32 |
| `ic-back_fix.png` | 640×160，4 态 ×160×160 | 弹窗返回 |
| `ic-close_fix.png` | 640×160，4 态 ×160×160 | 牌堆关闭 |
| `ic-piles_fix.png` | 640×160，3 格 ×160×160 | 抽牌堆 / 弃牌堆 / 除外区 |
| `slider_track_fix.png` | 128×16 | 设置滑条轨道 |
| `slider_knob_fix.png` | 16×16 | 设置滑条手柄 |
| `toggle_fix.png` | 64×16，2 格 ×32×16 | 设置开关 |
| `checkbox_fix.png` | 32×16，2 格 ×16×16 | 设置复选框 |
| `ic-settings_fix.png` | 972×246，4 态 ×243×246 | 设置按钮 |

## 地图八格顺序

`map_icons_fix.png` 的格子顺序是：

| 格 | 画面 | 类型 | MapNode.Type |
| --- | --- | --- | --- |
| 0 | 交叉刀剑 | 战斗 | BATTLE |
| 1 | 族群蜂巢 | 枢纽 | HUB（支援节点共用） |
| 2 | 皇冠 | 首领 | BOSS |
| 3 | 篝火 | 休息 | REST |
| 4 | 骷髅 | 精英 | ELITE |
| 5 | 钱袋 | 商店 | SHOP |
| 6 | 问号 | 事件 | EVENT |
| 7 | 拱门 | 起点 | START |

> 2026-12-05 核对：`map_icons_fix.png` 的实际格序与本文原先写的「战斗/首领/精英/事件/枢纽/休息/商店/起点」不一致（旧表把 README 的意图当成了事实），当时除战斗与起点外全部错位。上表按图集像素读出。支援节点没有专属图标，借用第 1 格。

`MapLocation._icon_index()` 按此顺序映射；图标使用 `Sprite3D` billboard、最近邻和状态色。
图标点击范围来自 `MapLocation.get_icon_screen_rect()` 的 AABB 投影矩形。

## 序列

`SequenceSelector` 不再把整张多态条当作按钮背景，而是拆成：

- 每个符号一个 `TextureRect` 底板：第一个用左端帧，最后一个用右端帧，中间用中间帧；
- 一个 `single_seq_container_fix.png` 容器叠加；
- 一个 `seq_symbols_fix.png` 符号叠加。

符号本身仍由 `Button` 承担点击和键盘焦点。每个按钮固定 40×40，`SequenceSelector` 的 `separation = 0`，左/中/右三帧底图首尾相接。

## 藏品栏

藏品栏改为单行 `HBoxContainer`，宽度紧贴已获得藏品控件，并从左向右排列；地图和战斗都从左侧开始，不再固定 12 列、不再自动换第二行。

## 引导角框

`GuideCorners` 是地图上的全屏 Control 层。对每个 `get_reachable_nodes()` 返回且**尚未访问**的节点：

- 用 `MapLocation.get_icon_screen_rect()` 找到图标矩形；
- 在其外画 12 帧 `guide_corners_fix.png` 动画；
- 相机旋转、缩放或刷新地图时更新位置。

## 尚未使用

`result_stamp_fix.png`（310×320，原「获取藏品详情/奖励预览」的底部垫图）已从藏品获取界面移除，当前没有代码引用；资源文件保留，若确认废弃可连同 `.import` 与 kit manifest 一起删除。


## 按钮主题变体

`public/ui/main_theme.tres` 为不同按钮图集提供 `theme_type_variation`，场景只写变体名，不再手写 `StyleBoxTexture`：

| 变体 | 图集 | 用途 |
| --- | --- | --- |
| `PrimaryButton` | `btn_primary_fix.png` | 主按钮，和默认 Button 相同 |
| `SecondaryButton` | `btn_secondary_fix.png` | 次级操作 |
| `DangerButton` | `btn_danger_fix.png` | 退出、放弃、危险操作 |
| `GhostButton` | `btn_ghost_fix.png` | 关闭、返回等轻量操作 |
| `EndTurnButton` | `btn_endturn_fix.png` | 战斗「结束回合」 |

每套图集固定为 128×16，四态各 32×16：normal `(0,0)`、hover `(32,0)`、pressed `(64,0)`、disabled `(96,0)`。所有按钮 StyleBox 不设 `texture_margin`，整格贴图直接铺满，避免四边被九宫格裁切；focus 使用同一图集的 hover 格。


## StyleBox 与主题资源

- `public/ui/styles/`：每个控件贴图对应的独立 `StyleBox`。
  - 按钮：5 套图集 × normal/hover/pressed/disabled/focus；
  - `panel_main.tres`、`cardslot.tres`、`dialog.tres`、`health_bar.tres`、`slider_track.tres`。
- `public/ui/themes/`：组合好的局部主题资源，供需要重载的控件直接挂 `theme`。
  - `button_primary_theme.tres`、`button_secondary_theme.tres`、`button_danger_theme.tres`、`button_ghost_theme.tres`、`button_endturn_theme.tres`；
  - `dialog_theme.tres`。
- `public/ui/main_theme.tres` 只保留全局字体、颜色、图标和控件主题入口，按钮/面板/滑条样式改为引用 `public/ui/styles/`。
- 结束回合按钮、获取藏品弹窗、奖励卡位、生命条分别在节点上重载局部主题或 StyleBox，不再把贴图参数重复写在场景里。
- 所有按钮 StyleBox 不设 `texture_margin`，保留完整四边；focus 使用对应图集的 hover 格。
