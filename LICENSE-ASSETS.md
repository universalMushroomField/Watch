# 阈值守望 · Watch 素材权利声明

本仓库的项目原创代码（脚本、着色器、场景程序逻辑、构建配置与技术文档）采用 [GNU Affero General Public License v3.0 only](LICENSE)（AGPL-3.0-only）。

团队原创非代码资产采用 **Creative Commons 署名 4.0 国际（CC BY 4.0）**。完整许可正文见 [LICENSES/CC-BY-4.0.txt](LICENSES/CC-BY-4.0.txt)。这些资产包括图标、插画、纹理、3D 模型、音频、色板、关卡与数值数据、文案和原创视觉设计资源，可按 CC BY 4.0 复制、分发和改编，也可用于商业项目。分享素材或改编版本时，应保留已有的作者署名和版权声明，提供许可链接，并注明是否作过修改。可在合理可行时附上项目来源链接。

署名示例：素材「卡框图标」，作者「《阈值守望》项目贡献者及协作者」，来源 [Watch 仓库](https://github.com/universalMushroomField/Watch)，采用 CC BY 4.0（https://creativecommons.org/licenses/by/4.0/）。修改情况：未修改。

| 路径 | 权利范围 |
| --- | --- |
| `public/ui/` | 团队原创图标和界面美术素材 |
| `cards/art/` | 团队原创卡框、插画和图标 |
| `public/meshs/terrain_mesh.res`、`components/templates/mesh_base.tscn` 内嵌的地形网格 | 团队原创地形美术资产 |
| `public/color_base.tres`、`public/color_palette_*.tres`、`public/themecolor.aco` | 团队原创色板资源 |
| `public/sprites/` | 团队原创或协作者授权的敌人、NPC 与收藏品 sprite |
| `public/audios/` | 团队原创音乐、音效与角色语音 |
| `collectibles/` 下的 `.fbx`、贴图与模型场景（`dao/`、`paper/`、`xie_bei/`、`dan_ke/`、`eye/`、`mo_gu/`、`tou_kui/`、`yao_ping/`、`flag/`、`ju_pian/`） | 协作者已授权随本项目按 CC BY 4.0 公开分发；署名「《阈值守望》项目贡献者及协作者」 |
| `collections/templates/` 下 `knife`、`paper`、`crystal_teacup` 的两类场景（`*.tscn` 与 `*_sc.tscn`） | 不包含独立美术素材：仅在运行时把上述模型渲染进 `SubViewport` 生成 sprite，权利状态随模型 |

素材即使内嵌在 Godot 场景、资源或游戏构建中，也适用对应的素材授权。场景的程序逻辑与技术配置适用 [AGPL-3.0-only](LICENSE)。

## 第三方资源

第三方资源适用各自的许可及署名要求：

- Fusion Pixel Font 按 [SIL Open Font License 1.1](LICENSES/OFL-1.1-Fusion-Pixel-Font.txt) 分发；版权声明与完整许可已保留在 `LICENSES/`。
- Godot Engine 4.7 按 [MIT License](LICENSES/MIT-Godot-Engine.txt) 分发；本项目未修改引擎源码。

完整第三方组件清单与使用位置见仓库根目录 [README.md](README.md) 的「第三方素材与组件」章节。第三方素材的权利归属和许可条件以该章节及 `LICENSES/` 中的许可正文为准。
