"""Claude 3D Builds の設計から書き出した STL を、Godot が読む glb に変える (`make models` が Blender の中で実行する)。

入力は `<設計のディレクトリ>/<物>_<部品>.stl.gz` (単位 mm、前が -Y、上が +Z)。物ごとに 1 つの glb を作り、部品は
`<部品>` という名前のメッシュにする。材質は入れず、Godot の側が部品の名前で当てる。
同じ入力からは同じ形ができる。

部品に残す三角形の数の上限は `<設計のディレクトリ>/triangles.json` (`<部品>` か `<物>_<部品>` -> 数) に書く。近くで見て輪郭が
角ばらない範囲で減らし、ふくらみの陰影を持つ大きな面は多く、小さい金具は少なくする。

使い方: blender --background --factory-startup --python-exit-code 1 --python <このファイル> -- <設計のディレクトリ> <glb の出力先>
"""

import gzip
import json
import math
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

import bpy

# これより急に折れる辺は、陰影をつなげず角として見せる (度)。丸めた角 (数度ずつ曲がる) はなめらかにつながる
SHARP_ANGLE_DEG = 40.0
MM_TO_M = 0.001
# 毛並みの層 (FurShells) が頂点の法線の向きへふくらませる部品。角で法線を分けると層が裂けるため、全部の辺をつなげる
SEAMLESS_SLOTS = {"fur", "muzzle", "lining"}


def load_part(stl_path: Path, slot: str, limit: int) -> bpy.types.Object:
    """STL 1 つを読み、m に直して三角形を limit まで減らし、陰影を整えたメッシュを返す。"""
    with tempfile.NamedTemporaryFile(suffix=".stl") as raw:
        raw.write(gzip.decompress(stl_path.read_bytes()))
        raw.flush()
        bpy.ops.wm.stl_import(filepath=raw.name, global_scale=MM_TO_M)
    part = bpy.context.view_layer.objects.active
    # 読み込みの縮尺は物の変形に入る。ModelMaterials の木目と織り目は頂点の座標で貼るため、頂点そのものを m にする
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    part.name = slot
    part.data.name = slot
    triangles = len(part.data.polygons)
    if triangles > limit:
        decimate = part.modifiers.new("decimate", "DECIMATE")
        decimate.ratio = limit / triangles
        bpy.ops.object.modifier_apply(modifier=decimate.name)
    part.data.shade_smooth()
    if slot not in SEAMLESS_SLOTS:
        part.data.set_sharp_from_angle(angle=math.radians(SHARP_ANGLE_DEG))
    print(f"part {stl_path.name}: {triangles} -> {len(part.data.polygons)} triangles")
    return part


def main() -> None:
    """設計のディレクトリの部品を物ごとにまとめ、glb に書き出す。部品が 1 つも無ければ失敗で終わる。"""
    design_dir, output_dir = (Path(argument) for argument in sys.argv[sys.argv.index("--") + 1 :])
    parts_by_model: dict[str, list[tuple[str, Path]]] = defaultdict(list)
    for stl_path in sorted(design_dir.glob("*.stl.gz")):
        model, slot = stl_path.name.removesuffix(".stl.gz").rsplit("_", 1)
        parts_by_model[model].append((slot, stl_path))
    if not parts_by_model:
        raise SystemExit(f"{design_dir} に *.stl.gz が無い")
    limits = json.loads((design_dir / "triangles.json").read_text())
    output_dir.mkdir(parents=True, exist_ok=True)
    for model, parts in parts_by_model.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for slot, stl_path in parts:
            # 同じ部品の名前でも物によって大きさが違うため、<物>_<部品> の値があればそれを使う
            load_part(stl_path, slot, limits.get(f"{model}_{slot}") or limits[slot])
        bpy.ops.export_scene.gltf(
            filepath=str(output_dir / f"{model}.glb"),
            export_format="GLB",
            export_yup=True,
            export_materials="NONE",
            export_texcoords=False,
            export_animations=False,
        )
    print("convert OK")


main()
