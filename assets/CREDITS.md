# 素材のクレジット

`assets/` に置く素材の出典とライセンス。記録の規約は `~/.claude/rules/coding-rules-general-assets-license.md`。

素材を追加・差し替えたら、同じ変更でここに記録する。各素材のファイルは `assets/` からの相対パスをバッククォートで囲んで書く。

## フォント

- ファイル: `fonts/NotoSansJP[wght].ttf` (ライセンス全文は `fonts/OFL.txt`)
- 素材名・作者: Noto Sans JP (Variable font。wght 軸を持つ) / Adobe ほか (著作権表記は `fonts/OFL.txt` の先頭: Copyright 2014-2021 Adobe, Reserved Font Name 'Source')
- 入手 URL: https://github.com/google/fonts/blob/main/ofl/notosansjp/NotoSansJP%5Bwght%5D.ttf (bannzai/goki-hunter が 2026-10-19 に取得したファイルを 2026-11-25 に写した。goki-hunter の取得時点で `ofl/notosansjp` を最後に変更したコミットは 66a36c8c94b1a5d992ee4e7f392fccfe4945767c)
- ライセンス: SIL Open Font License 1.1 (全文を同梱する)。クレジット表記は不要
- 改変: なし
- 用途: プロジェクト全体の既定フォント (`scripts/main.gd` の `FONT`。メインシーンの theme の `default_font` に設定する)。Godot の既定フォントは日本語の字形を持たず、CI の Linux ランナーには日本語のシステムフォントも無いため同梱する

## BGM

どの画面で鳴らすかは `scripts/audio/audio_catalog.gd` を正とする。

- ファイル: `audio/bgm_title.ogg`
- 素材名・作者: Prologue Theme / CleytonKauffman
- 入手 URL: https://opengameart.org/content/prologue-theme
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要
- 改変: `Prologue Theme.zip` 内の `Prologue Theme.ogg` を取り出し、ファイル名を変更し、読み込み負荷とリポジトリ容量を抑えるため OGG Vorbis (`-q:a 4`) で再エンコード

- ファイル: `audio/bgm_mansion.ogg`
- 素材名・作者: Hot Spring Town (`hot_spring_town_1.ogg`) / Kistol
- 入手 URL: https://opengameart.org/content/hot-springs-town (2026-11-27 に取得)
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要 (作者の任意記載: "No credits necessary, though you may credit me as Kistol if you would like.")
- 改変: ファイル名を変更し、読み込み負荷とリポジトリ容量を抑えるため OGG Vorbis (libvorbis `-q:a 4`) で再エンコード (配布元は `q0.8` の 4.4MB。再エンコード後 2.1MB)
- 経緯: 2026-11-27 まで使っていた Snowfall (Kistol, CC0) を、owner の「微妙に不気味」の感想を受けて差し替えた (issue #79)

## 効果音

どの出来事で鳴らすかは `scripts/audio/audio_catalog.gd` を正とする。

- ファイル: `audio/sfx_pluck_hair.ogg`
- 素材名・作者: Classic fanfare lick (`fanfare_3.ogg`) / fvcalderan
- 入手 URL: https://opengameart.org/content/classic-fanfare-lick
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要
- 改変: ファイル名変更のみ

- ファイル: `audio/sfx_earn_money.ogg`
- 素材名・作者: Purchasing Sound Effect (`snd_purchase_0.wav`) / Spring Spring
- 入手 URL: https://opengameart.org/content/purchasing-sound-effect
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要
- 改変: ファイル名変更、および読み込み負荷と容量を抑えるため 44.1kHz OGG Vorbis (`-q:a 5`) へ再エンコード

- ファイル: `audio/sfx_buy_tool.ogg`
- 素材名・作者: Interface Sounds (`Audio/confirmation_002.ogg`) / Kenney
- 入手 URL: https://opengameart.org/content/interface-sounds
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要
- 改変: `kenney_interfaceSounds.zip` から取り出し、ファイル名変更のみ

- ファイル: `audio/sfx_button.ogg`
- 素材名・作者: Interface Sounds (`Audio/click_001.ogg`) / Kenney
- 入手 URL: https://opengameart.org/content/interface-sounds
- ライセンス: CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/)。クレジット表記は不要
- 改変: `kenney_interfaceSounds.zip` から取り出し、ファイル名変更のみ

`audio/sfx_peel.ogg`・`audio/sfx_scrub.ogg`・`audio/sfx_suction.ogg`・`audio/sfx_pinch.ogg` は本作のために自作した効果音。Python でノイズと正弦波を合成し、テープの粘着面がはがれる断続音、スポンジの摩擦音、掃除機のモーターと風、ピンセットの短い金属音を作り、FFmpeg で Ogg Vorbis に変換した。外部音源は使用していない。

## 3D モデル

ホテル・猫島・街に置く物 (`models/buildings/`) の glb は、下の屋敷の家具と同じ手順で `designs/buildings/` から作った自作の形。床・道路・柵・旗・海・雲・島・岩・遠くのビル・電球の紐などは `scripts/building/` のコードで組み立てた自作の形。外部のモデルや画像は使っていない。

屋敷の家具 4 種 (`models/furniture/` の `sofa.glb`・`table.glb`・`sideboard.glb`・`chair.glb`) は、このプロジェクトで Claude 3D Builds を使って設計し (`designs/furniture/`)、Blender で glb に変えた自作の形。外部のモデルは使っていない。

屋敷の部屋の飾り (`models/decor/`) とスーツ掛け (`models/clothes/`) の glb も、同じ手順で `designs/decor/`・`designs/clothes/` から作った自作の形。外部のモデルは使っていない。

手に持つ道具と探し物 (`models/tools/`) の glb も、同じ手順で `designs/tools/` から作った自作の形。外部のモデルは使っていない。

大型の道具と運転席 (`models/machines/`)・買取業者 (`models/trader/`) の glb も、同じ手順で `designs/machines/`・`designs/trader/` から作った自作の形。外部のモデルは使っていない。

猫の体と脚 (`models/cat/`)・掃除ロボット (`models/robot/`) の glb も、同じ手順で `designs/cat/`・`designs/robot/` から作った自作の形。外部のモデルは使っていない。

屋敷の腰板・見切り・回り縁と窓の外の景色は、`scripts/look/` のコードで組み立てた自作の形と絵。猫の顔の部品と毛並みは `scripts/automation/cat_shape.gd`・`scripts/look/fur_shells.gd` で組み立てた自作の形。

## 布の素材 (テクスチャ)

表面の凹凸 (OpenGL の向きの法線) を使い、色はゲームが付ける。色の写真を使うのは、手に持つ道具の袖 (`scripts/tools/hand_tool_models.gd`) だけ。どの物に貼るかは `ModelMaterials.fabric` (`scripts/look/model_materials.gd`) の呼び出し元を正とする。Poly Haven の素材の利用条件は https://polyhaven.com/license (CC0 1.0)。

- ファイル: `textures/dirty_carpet/` (`dirty_carpet_nor_gl_1k.jpg`)
- 素材名・作者: Dirty Carpet / Rohit Seervi (Poly Haven)
- 入手 URL: https://polyhaven.com/a/dirty_carpet (nor_gl の 1k の jpg)
- ライセンス: CC0 1.0。クレジット表記は不要
- 改変: なし

- ファイル: `textures/knitted_fleece/`
- 素材名・作者: Knitted Fleece / colormass・Rico Cilliers (Poly Haven)
- 入手 URL: https://polyhaven.com/a/knitted_fleece (1k の jpg)
- ライセンス: CC0 1.0。クレジット表記は不要
- 改変: なし

- ファイル: `textures/poly_wool_herringbone/`
- 素材名・作者: Poly Wool Herringbone / colormass・Rico Cilliers (Poly Haven)
- 入手 URL: https://polyhaven.com/a/poly_wool_herringbone (1k の jpg)
- ライセンス: CC0 1.0。クレジット表記は不要
- 改変: なし

## 毛の見た目

`textures/floor_fur_wisp.png` (床に積もった毛の山の絵) と `textures/hair_wisp_card.png` (毛束の 1 本に貼る絵) は、本作のために `scripts/assets/generate_fur_textures.py` (Python の Pillow で乱数の種を固定して先細りの毛を重ねる) で描いた画像。外部の素材・画像生成 AI は使っていない。床の毛の山の絵は端をまたぐ毛を反対側にも描き、並べてもつなぎ目が出ない。
