# 0004. 屋敷の家具の形は、Claude 3D Builds の設計から作った glb で持つ

## Status

Accepted (2026-12-29)

## Context

- 屋敷の家具 4 種 (ソファ・机・サイドボード・椅子) の形は、GDScript で角の丸い箱・回転体・球を足して作っていた。布のふくらみ・縫い目の縁取り・波形の板のように、面がなめらかにつながる形や輪郭の曲線は、この足し合わせでは作りにくい
- owner が 3D モデルの作り直しを頼み (2026-12-28)、作り方に「Claude Builds」を指定した (2026-12-29。起票したセッションは Claude 3D Builds と読んだ。issue #249)
- 3D Builds は実物を作るための設計の道具で、設計は Partdown というテキスト。書き出せるのは STL・3MF・STEP で、Godot が読む glb は書き出せない。STL は色も部品の名前も持たない
- 毛の付く面の位置は `MansionBuilder` と `ObjectFaceRules` の比率が決めていて、家具の表面がずれると毛が浮くか埋まる

## Decision

- 屋敷の家具 4 種の形は、`designs/furniture/` の Partdown の設計を元に作り、ゲームは `assets/models/furniture/<物>.glb` を読む
- 設計は、材質ごとに 1 つの部品のファイル (`<物>_<部品>.part`) に分ける。glb の中のメッシュの名前を部品の名前にし、`FurnitureModels` がその名前で `ModelMaterials` の材質を当てる。色と材質は今までどおり `ModelMaterials` だけが決める
- 書き出した STL は、`make pack-models` で三角形を減らして縮め、設計の隣に入れる。`make models` がそれを glb に変える。どちらも Blender を画面なしで動かす。3D Builds の道具はリポジトリに入れられないため、STL を入れておけば、道具が無くても glb を作り直せる
- 描く三角形の数は、`make models` の部品ごとの上限で抑える
- 家具の大きさと毛の面の位置は変えず、設計の側を合わせる。ずれは `make selfcheck` が検査する

## Consequences

- 形を変える時は、設計を直し、3D Builds の道具で STL を書き出し、`make pack-models STL_DIR=<書き出し先> MODEL_GROUP=furniture`・`make models`・`make import` の順に実行する。手順は [designs/README.md](../../designs/README.md)
- glb と STL の分だけリポジトリが大きくなる
- 家具の寸法を大きく変えると、glb は箱に合わせて伸び縮みするだけで、丸みの半径も一緒に伸びる。比率を変える時は設計から直す
- 家具以外の物に広げる決定は [ADR 0005](0005-other-object-shapes-from-3d-builds.md)
