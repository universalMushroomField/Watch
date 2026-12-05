# cards/art — 卡面素材

由 `tools/finalize_pack.py` 从 `待处理图包2/` 生成：OKLab 映射到 `public/color_base.tres` 的 45 色 → alpha 二值化 → 卡图缩到 100×100、宝石缩到 16×16。

- 全部颜色都在工程色板内（17 张合计 34 色）。
- 卡图统一压平到卡框底色 `#201F23`，四边满铺，放进窗口不会有接缝。
- 卡框保留 100×100 的透空窗口（alpha=0），卡图垫在下面。

## 文件

| 文件 | 尺寸 | 说明 |
|---|---|---|
| `frame_common.png` | 128×192 | 普通卡框 |
| `frame_uncommon.png` | 128×192 | 罕见卡框（顶部双线 + 护角） |
| `frame_rare.png` | 128×192 | 稀有卡框（金线 + 铭牌位） |
| `frame_curse.png` | 128×192 | 负面卡框（破边 + 暗橄榄 + 红脉） |
| `gem_attack.png` | 16×16 | 类型宝石 · 攻（红） |
| `gem_defend.png` | 16×16 | 类型宝石 · 守（蓝） |
| `gem_special.png` | 16×16 | 类型宝石 · 特殊（琥珀） |
| `ill_attack.png` | 100×100 | 攻 · 断带 |
| `ill_break.png` | 100×100 | 破阵 · 碎壁 |
| `ill_sweep.png` | 100×100 | 横扫 · 破囊 |
| `ill_defend.png` | 100×100 | 守 · 叠甲 |
| `ill_parry.png` | 100×100 | 卸力 · 偏转 |
| `ill_convert.png` | 100×100 | 转守 · 换结 |
| `ill_guard.png` | 100×100 | 固守 · 合拢 |
| `ill_prep.png` | 100×100 | 整备 · 补给点 |
| `ill_flex.png` | 100×100 | 灵活 · 换色 |
| `ill_empty.png` | 100×100 | 空位 · 空槽 |

## 用法

卡框用 `StyleBoxTexture`（边距 24），窗口区域保持透明；卡图用 `TextureRect` 填满 100×100 的窗口，四边对齐。
宝石 16×16 叠在窗口右下角 (100,112)。

导入设置：Filter = Nearest、Mipmaps 关、Compress = Lossless。
