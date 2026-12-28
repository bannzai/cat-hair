# 3D モデルの設計

ゲームに出す物の形の設計。`furniture/` に屋敷の家具 4 種がある。作り方を決めた理由は [ADR 0004](../documents/adr/0004-furniture-shapes-from-3d-builds-as-glb.md)。

- `<物>_<部品>.part`: 部品の設計 (Claude 3D Builds の Partdown)。部品は材質ごとに分ける。単位は mm、前が -Y、上が +Z、床が Z = 0
- `<物>.asm`: 部品を組んだ全体。3D Builds で全体の見た目を確かめるために使い、ゲームは読まない
- `<物>_<部品>.stl.gz`: 設計から書き出して三角形を減らした形。`make models` の入力

## 形を変える手順

1. `.part` を直す。毛の付く面 (座面・背もたれ・肘掛け・天板・側面) は、`scripts/mansion/mansion_builder.gd` と `scripts/mansion/object_face_rules.gd` の比率の位置から動かさない
2. 3D Builds の artifact を作り、`.part` と `.asm` を、名前の末尾に `.txt` を付けて (例: `sofa_cloth.part.txt`) artifact の `project/` に置く。artifact の `cli.mjs` の使い方は、artifact の説明 (`describe_type`) に従う
3. 変えた部品を、1 つずつ STL に書き出す: `node artifact-type/cli.mjs project ++only sofa_cloth.part ++stl <絶対パス>/sofa_cloth.stl`
4. `make pack-models STL_DIR=<STL を書き出したディレクトリ>`
5. `make models` (Blender 5.2 で確認)
6. `make import` の後、`make selfcheck` で毛の面とのずれを確かめる

部品の名前を足す時は、`scripts/mansion/furniture_models.gd` の `_part_material` と `scripts/models/convert_designs_to_glb.py` の `TRIANGLE_LIMITS` に足す。
