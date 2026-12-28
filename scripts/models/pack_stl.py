"""3D Builds が書き出した STL を、リポジトリに入れる大きさに詰める (`make pack-models` が Blender の中で実行する)。

回転体の脚などは 1 部品で 50 万枚を超える三角形になり、そのまま入れるとリポジトリが数十 MB 増える。glb にする時にも減らすため、
その数倍の細かさを残して減らし、gzip で縮めて `<物>_<部品>.stl.gz` に書く。同じ入力からは同じ形ができる。

使い方: blender --background --factory-startup --python-exit-code 1 --python <このファイル> -- <STL のディレクトリ> <出力先>
"""

import gzip
import json
import sys
import tempfile
from pathlib import Path

import bpy

# glb の部品の上限 (出力先の triangles.json) の何倍の三角形を残すか。形の細部は glb の側で決めるため、余裕を持たせる
KEEP_RATIO = 4


def pack(stl_path: Path, output_dir: Path, limit: int) -> None:
    """STL 1 つの三角形を limit まで減らし、gzip で縮めて output_dir に書く (同じ名前のファイルは上書きする)。"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.wm.stl_import(filepath=str(stl_path))
    part = bpy.context.view_layer.objects.active
    triangles = len(part.data.polygons)
    if triangles > limit:
        decimate = part.modifiers.new("decimate", "DECIMATE")
        decimate.ratio = limit / triangles
        bpy.ops.object.modifier_apply(modifier=decimate.name)
    with tempfile.TemporaryDirectory() as work_dir:
        packed = Path(work_dir) / stl_path.name
        bpy.ops.wm.stl_export(filepath=str(packed))
        # mtime を固定し、中身が同じなら同じファイルにする
        (output_dir / f"{stl_path.name}.gz").write_bytes(gzip.compress(packed.read_bytes(), mtime=0))
    print(f"pack {stl_path.name}: {triangles} -> {len(part.data.polygons)} triangles")


def main() -> None:
    """引数の STL のディレクトリにある部品を全部詰める。1 つも無ければ失敗で終わる。"""
    stl_dir, output_dir = (Path(argument) for argument in sys.argv[sys.argv.index("--") + 1 :])
    stl_paths = sorted(stl_dir.glob("*_*.stl"))
    if not stl_paths:
        raise SystemExit(f"{stl_dir} に *.stl が無い")
    limits = json.loads((output_dir / "triangles.json").read_text())
    for stl_path in stl_paths:
        pack(stl_path, output_dir, KEEP_RATIO * (limits.get(stl_path.stem) or limits[stl_path.stem.rsplit("_", 1)[1]]))
    print("pack OK")


main()
