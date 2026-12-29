# 3D モデルの設計

ゲームに出す物の形の設計。まとまりごとにディレクトリを分け、glb は `assets/models/<まとまり>/` に入る。作り方を決めた理由は [ADR 0004](../documents/adr/0004-furniture-shapes-from-3d-builds-as-glb.md)、家具以外に広げた理由は [ADR 0005](../documents/adr/0005-other-object-shapes-from-3d-builds.md)、猫と掃除ロボットは [ADR 0006](../documents/adr/0006-cat-and-robot-shapes-from-3d-builds.md)。

- `furniture/`: 屋敷の家具 4 種
- `decor/`: 屋敷の部屋の飾り・灯り・窓枠
- `clothes/`: 屋敷のスーツ掛け (上着・ハンガー・台)
- `tools/`: 手に持つ道具・手袋・袖と、探し物
- `machines/`: 大型の道具 (アンドロイド・毛の加工機・ダンプカー・リネン用の機械とワゴン・粘着シートのロール) と、乗り物 4 種の運転席
- `trader/`: 買取業者
- `cat/`: 猫の体と脚 (3 匹で同じ形。毛色と毛の長さはゲームの側で付ける)
- `robot/`: 掃除ロボット
- `buildings/`: ホテル・猫島・街に置く物と、猫にちなんだ形 (肉球・魚・猫の耳)

- `<物>_<部品>.part`: 部品の設計 (Claude 3D Builds の Partdown)。部品は材質ごとに分ける。単位は mm、上が +Z、床が Z = 0。前は、部屋に置く物が -Y、手に持つ道具・大型の道具・買取業者・猫 (ゲームで -Z を向く物) が +Y、掃除ロボットが +X。運転席と手に持つ道具の原点は床ではなく、目と手の位置 (ローラーの筒とピンセットの腕は、回る軸)
- `<物>.asm`: 部品を組んだ全体。3D Builds で全体の見た目を確かめるために使い、ゲームは読まない
- `<物>_<部品>.stl.gz`: 設計から書き出して三角形を減らした形。`make models` の入力
- `triangles.json`: glb の部品に残す三角形の数の上限 (`<部品>` か `<物>_<部品>` -> 数)

## 形を変える手順

1. `.part` を直す。毛の付く面 (座面・背もたれ・肘掛け・天板・側面) は、`scripts/mansion/mansion_builder.gd` と `scripts/mansion/object_face_rules.gd` の比率の位置から動かさない
2. 3D Builds の artifact を作り、`.part` と `.asm` を、名前の末尾に `.txt` を付けて (例: `sofa_cloth.part.txt`) artifact の `project/` に置く。artifact の `cli.mjs` の使い方は、artifact の説明 (`describe_type`) に従う
3. 変えた部品を、1 つずつ STL に書き出す: `node artifact-type/cli.mjs model.export project '{"only":"sofa_cloth.part","file":"<絶対パス>/sofa_cloth.stl"}'` (2026-12-29 の版の書き方。引数は `node artifact-type/cli.mjs ++help model.export` で確かめる)
4. `make pack-models MODEL_GROUP=<まとまり> STL_DIR=<STL を書き出したディレクトリ>`
5. `make models MODEL_GROUPS=<まとまり>` (Blender 5.2 で確認)
6. `make import` の後、`make selfcheck` で、毛の面とのずれ、手に持つ道具の照準に当てる点とのずれ、glb に入っていない部品が無いことを確かめる

部品の名前を足す時は、`triangles.json` と、その物を置くコードの材質の対応 (家具は `scripts/mansion/furniture_models.gd` の `_part_material`、ほかは `ModelBuilder.design` に渡す表) に足す。
