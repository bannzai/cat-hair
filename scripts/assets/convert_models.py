"""既製の 3D モデル (OpenGameArt の CC0) を、Godot が Blender 無しで読める glb に書き出す Blender のスクリプト。
.github/workflows/convert-models.yml が GitHub Actions のランナーで実行する (開発マシンでは 3D のアプリを起動しないため。
AGENTS.md「検証方法」)。書き出した glb は assets/models/ に commit し、ゲームはこのスクリプトを実行しない。

使い方: blender -b [<.blend>] -P scripts/assets/convert_models.py -- <種類> <出力の glb> [<入力>...] [<確認の絵の出力先>]
  種類 buyer: <.blend> に NPC male Steve の steve_npc1.blend を渡し、入力に同じ zip を展開したディレクトリを渡す。
              顔と頭の写真のテクスチャを、写真でない単色に差し替える (Steam で売る物に実在の人の顔を出さないため。
              issue #15 で決めた)。単色の顔に、白目と黒目・眉・鼻・唇の形と、頭の上と後ろの髪の色を足す (顔が単色の面に
              見えたため。issue #147)。立ち姿の動き (idol) の最初の形でメッシュを固め、骨を外す (動かさない置き物のため)
              確認の絵の出力先のディレクトリを渡すと、書き出した後に顔と全身を Cycles で描いた PNG を置く (Godot の CI を
              待たずに形を目視するため)
読んだモデルの骨・メッシュ・材質・画像の一覧を標準出力に出す (ゲーム側の大きさを決める材料)。
"""
import os
import sys

import bpy
import mathutils

# steve_npc1.blend の材質ごとに貼る画像 (zip の中のファイル名)。この blend は古い Blender の材質の形式で画像を
# 持つため、今の Blender で開くと画像のつながりが失われる (2 回目の変換の glb に画像が 0 枚だった)。そのため材質の
# 名前で貼り直す。写真から作られた顔・頭・耳・口・目 (headHDmale512.jpg・2014-12-31 22.17.24.jpg・mouth SUPER!.png・
# myeye.jpg) は貼らず、下の単色にする (Steam で売る物に実在の人の顔を出さないため。issue #15 で決めた)
BUYER_TEXTURE_FILES = {
    "shirt": "shirt.jpg",
    "manpants": "cargopantsuv.jpg",
    "super arms 2": "arms2.png",
    "black fancy shoes.000": "shoes!.png",
}
# 写真の代わりに単色にする材質と色 (RGBA。sRGB の 0〜1)。肌は同じ zip の arms2.png の腕の肌に近い明るさの見当、
# 目の材質 (eye.000) は白目の少し黄みのある白にし、黒目は下の IRIS_COLOR の形を前に重ねる
FACE_SKIN_COLOR = (0.80, 0.62, 0.52, 1.0)
SCLERA_COLOR = (0.90, 0.88, 0.84, 1.0)
BUYER_FLAT_COLORS = {
    "headHDmale.000": FACE_SKIN_COLOR,
    "ear": FACE_SKIN_COLOR,
    "mouth2.000": FACE_SKIN_COLOR,
    "eye.000": SCLERA_COLOR,
}
# 顔に足す部位の材質と色。黒目は焦げ茶、髪と眉は黒に近い焦げ茶 (服の濃い灰と見分けられる暖色)、唇は肌より赤く暗い色
IRIS_COLOR = (0.12, 0.07, 0.04, 1.0)
HAIR_COLOR = (0.09, 0.06, 0.04, 1.0)
LIP_COLOR = (0.62, 0.36, 0.32, 1.0)
FACE_PART_COLORS = {
    "iris": IRIS_COLOR,
    "hair": HAIR_COLOR,
    "lip": LIP_COLOR,
    "nose": FACE_SKIN_COLOR,
    "sclera": SCLERA_COLOR,
}
# 頭の髪の生え際。目の中心の高さからの上げ幅と、顔の前の面 (目の前の端) からの奥行 (どちらも blend の単位。
# 目の中心の間隔 0.136 が人の 6.3 cm に当たるため、1 単位はおよそ 46 cm)。額の生え際は、額の上の端の面
# (目の中心から 0.11〜0.13 上。面の中心の高さを出して測った) を髪にする高さ、
# こめかみは目の高さの少し上、耳より後ろは首の付け根まで
HAIRLINE_FRONT_RISE = 0.11
HAIRLINE_TEMPLE_DEPTH = 0.11
HAIRLINE_TEMPLE_RISE = 0.03
HAIRLINE_BACK_DEPTH = 0.18
HAIRLINE_BACK_DROP = 0.13
# 鼻を足すかを決める、目の高さの顔の面からの鼻先の出っ張りの下限 (blend の単位。人の鼻の高さ 2 cm の半分ほど)
NOSE_MIN_PROTRUSION = 0.02
# 立ち姿として固める動きの名前と、その動きの中の時刻 (frame)。steve_npc1.blend の動きの一覧 (ACTION の行) の、
# 立って待つ動き idol の最初の形
STANDING_ACTION_NAME = "idol"
STANDING_FRAME = 1


def dump_scene() -> None:
    """読み込んだ場面の物・骨・材質・画像の一覧を出す"""
    for obj in bpy.data.objects:
        print("OBJECT", obj.name, obj.type, "dims", tuple(round(component, 4) for component in obj.dimensions), "loc",
              tuple(round(component, 4) for component in obj.location), "parent", obj.parent.name if obj.parent else None)
        if obj.type == "MESH":
            print("  MESH verts", len(obj.data.vertices), "polys", len(obj.data.polygons),
                  "groups", len(obj.vertex_groups), "materials", [slot.name if slot else None for slot in obj.data.materials])
        if obj.type == "ARMATURE":
            for bone in obj.data.bones:
                print("  BONE", bone.name, "parent", bone.parent.name if bone.parent else None,
                      "head", tuple(round(component, 4) for component in bone.head_local),
                      "tail", tuple(round(component, 4) for component in bone.tail_local))
    for image in bpy.data.images:
        print("IMAGE", image.name, image.filepath, tuple(image.size))
    for action in bpy.data.actions:
        print("ACTION", action.name, tuple(action.frame_range))


def principled_material(material: bpy.types.Material) -> bpy.types.Node:
    """材質のノードを、Principled BSDF が出力につながっただけの形に作り直し、その BSDF を返す"""
    material.use_nodes = True
    nodes = material.node_tree.nodes
    nodes.clear()
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    material.node_tree.links.new(bsdf.outputs["BSDF"], nodes.new("ShaderNodeOutputMaterial").inputs["Surface"])
    return bsdf


def assign_buyer_materials(source_dir: str) -> None:
    """買取業者の材質を、服・腕・靴は zip の画像、顔・耳・口・目は単色にする。どちらの一覧にも無い材質があれば
    止める (写真の画像が残ったまま書き出さないため)"""
    for material in bpy.data.materials:
        if material.users == 0:
            continue
        bsdf = principled_material(material)
        # 布と肌は光沢が少ないため、既定の 0.5 より艶を消す
        bsdf.inputs["Roughness"].default_value = 0.8
        if material.name in BUYER_TEXTURE_FILES:
            image = bpy.data.images.load(os.path.join(source_dir, BUYER_TEXTURE_FILES[material.name]))
            image.pack()
            texture_node = material.node_tree.nodes.new("ShaderNodeTexImage")
            texture_node.image = image
            material.node_tree.links.new(texture_node.outputs["Color"], bsdf.inputs["Base Color"])
            print("TEXTURE", material.name, image.name)
        elif material.name in BUYER_FLAT_COLORS:
            bsdf.inputs["Base Color"].default_value = BUYER_FLAT_COLORS[material.name]
            print("FLAT", material.name, BUYER_FLAT_COLORS[material.name])
        else:
            raise SystemExit("material without assignment: " + material.name)


def flat_material(name: str, color: tuple) -> bpy.types.Material:
    """単色で艶の少ない材質を作って返す"""
    material = bpy.data.materials.new(name)
    bsdf = principled_material(material)
    bsdf.inputs["Base Color"].default_value = color
    # 肌と髪は光沢が少ないため、既定の 0.5 より艶を消す (assign_buyer_materials と同じ)
    bsdf.inputs["Roughness"].default_value = 0.8
    return material


def world_bounds(obj: bpy.types.Object) -> tuple:
    """物 obj の頂点の世界座標の最小と最大の点を返す"""
    points = [obj.matrix_world @ vertex.co for vertex in obj.data.vertices]
    return (
        mathutils.Vector([min(point[axis] for point in points) for axis in range(3)]),
        mathutils.Vector([max(point[axis] for point in points) for axis in range(3)]),
    )


def face_surface(x: float, z: float) -> tuple:
    """顔の前 (-Y) から +Y へ線を当て、高さ z・横 x で最初に当たる頭の面の点と法線を返す。当たらなければ止める"""
    hit, location, normal, _index, _obj, _matrix = bpy.context.scene.ray_cast(
        bpy.context.evaluated_depsgraph_get(), mathutils.Vector((x, -3.0, z)), mathutils.Vector((0.0, 1.0, 0.0))
    )
    if not hit:
        raise SystemExit("face surface not found at x=%.3f z=%.3f" % (x, z))
    return location, normal


def add_face_part(name: str, location: mathutils.Vector, scale: tuple, rotation: tuple,
                  material: bpy.types.Material) -> None:
    """半径 1 の球を scale で伸縮した部位を location に置き、material を貼る"""
    # 16 x 10 は、顔の寄りの撮影 (85 mm) で目・唇の輪郭が角張って見えず、部位が小さいため頂点を増やしても見た目が変わらない数
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=1.0, location=location)
    part = bpy.context.active_object
    part.name = name
    part.scale = scale
    part.rotation_euler = rotation
    part.data.materials.append(material)
    bpy.ops.object.shade_smooth()


def add_face_features() -> None:
    """単色の顔に、白目・黒目・眉・唇 (と出っ張りの足りない時は鼻) の形を足し、頭の上と後ろの面を髪の色にする。
    位置は目の材質の物の範囲と、顔の前から当てた線で測った面から決める"""
    materials = {name: flat_material(name, color) for name, color in FACE_PART_COLORS.items()}
    eyes = sorted([obj for obj in bpy.data.objects if obj.type == "MESH" and obj.name.startswith("eye.")],
                  key=lambda obj: obj.location.x)
    if len(eyes) != 2:
        raise SystemExit("expected 2 eye objects, found %d" % len(eyes))
    eye_bounds = [world_bounds(eye) for eye in eyes]
    eye_z = sum((low.z + high.z) * 0.5 for low, high in eye_bounds) / 2.0
    face_front_y = min(low.y for low, _high in eye_bounds)
    for index, (low, high) in enumerate(eye_bounds):
        center = (low + high) * 0.5
        height = high.z - low.z
        # 目の物は顔の面より奥に沈んだ眼球で白目が見えないため、目の穴に白目の楕円の板を置き、その前に黒目を重ねる。
        # 眼球の高さ (0.061。人の 2.8 cm) のままでは目が丸く大きく見えるため、白目は眼球の幅の 8.4 割・高さの 4 割
        # (人の目の幅 2.4 cm・開いた高さ 1.1 cm の見当)、黒目は白目の高さより少し小さい径にする
        socket_y = face_surface(center.x, center.z)[0].y
        sclera_half_z = height * 0.2
        add_face_part("sclera.%d" % index, mathutils.Vector((center.x, socket_y - 0.002, center.z)),
                      ((high.x - low.x) * 0.42, 0.006, sclera_half_z), (0.0, 0.0, 0.0), materials["sclera"])
        iris_radius = sclera_half_z * 0.95
        add_face_part("iris.%d" % index, mathutils.Vector((center.x, socket_y - 0.007, center.z)),
                      (iris_radius, 0.003, iris_radius), (0.0, 0.0, 0.0), materials["iris"])
        # 眉は目の上の端から目の高さ分ほど上に、目の幅より少し長く置き、外側の端を少し下げる
        brow_location, brow_normal = face_surface(center.x, high.z + height * 0.9)
        add_face_part("brow.%d" % index, brow_location + brow_normal * 0.004,
                      ((high.x - low.x) * 0.62, 0.006, 0.0065),
                      (0.0, (-0.18 if center.x < 0.0 else 0.18), 0.0), materials["hair"])
    nose_profile = [face_surface(0.0, eye_z - step * 0.01)[0].y for step in range(3, 12)]
    protrusion = face_surface(0.0, eye_z)[0].y - min(nose_profile)
    print("FACE eye_z", round(eye_z, 4), "front_y", round(face_front_y, 4), "nose protrusion", round(protrusion, 4),
          "profile", [round(value, 4) for value in nose_profile])
    if protrusion < NOSE_MIN_PROTRUSION:
        add_face_part("nose", face_surface(0.0, eye_z - 0.075)[0] + mathutils.Vector((0.0, -0.012, 0.0)), (0.017, 0.022, 0.034),
                      (0.25, 0.0, 0.0), materials["nose"])
    # 口は目の中心から人の 7 cm (0.15 単位) 下。上唇と下唇を少し離して重ね、間の影で口の線を見せる
    mouth_location, mouth_normal = face_surface(0.0, eye_z - 0.15)
    for name, rise, size in (("lip.upper", 0.007, (0.034, 0.008, 0.007)), ("lip.lower", -0.009, (0.03, 0.009, 0.009))):
        add_face_part(name, mouth_location + mouth_normal * 0.003 + mathutils.Vector((0.0, 0.0, rise)), size,
                      (0.0, 0.0, 0.0), materials["lip"])
    paint_hair(materials["hair"], eye_z, face_front_y)


def paint_hair(hair: bpy.types.Material, eye_z: float, face_front_y: float) -> None:
    """頭 (headHDmale) の面のうち、生え際 (HAIRLINE_*) より上と後ろの面を髪の材質にする"""
    head = bpy.data.objects["headHDmale"]
    head.data.materials.append(hair)
    hair_index = len(head.data.materials) - 1
    painted = 0
    for polygon in head.data.polygons:
        center = head.matrix_world @ polygon.center
        depth = center.y - face_front_y
        if (center.z > eye_z + HAIRLINE_FRONT_RISE
                or (depth > HAIRLINE_TEMPLE_DEPTH and center.z > eye_z + HAIRLINE_TEMPLE_RISE)
                or (depth > HAIRLINE_BACK_DEPTH and center.z > eye_z - HAIRLINE_BACK_DROP)):
            polygon.material_index = hair_index
            painted += 1
    low, high = world_bounds(head)
    print("HAIR painted", painted, "of", len(head.data.polygons), "head bounds", tuple(round(axis, 4) for axis in low),
          tuple(round(axis, 4) for axis in high))


def render_preview(out_dir: str) -> None:
    """顔の寄り・全身・頭の横・頭の後ろを Cycles (CPU) で描き、out_dir に buyer-face.png・buyer-body.png・
    buyer-head-side.png・buyer-head-back.png を置く"""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    # 32 は肌と髪の面の粒が目視の邪魔にならず、ランナーで 1 枚 1 分以内に描ける見当
    scene.cycles.samples = 32
    # 640 四方は、顔の寄りで目・眉・唇の形が見分けられ、4 枚を描く時間がランナーで数分に収まる大きさ
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    bpy.ops.object.light_add(type="SUN", location=(1.0, -3.0, 4.0))
    # 強さ 3 と向きは、顔の前の左上から当て、肌が白く飛ばず目の穴と鼻の下に影が出る見当 (確認の絵を見て決めた)
    bpy.context.active_object.data.energy = 3.0
    bpy.context.active_object.rotation_euler = (0.9, 0.2, 0.3)
    head_low, head_high = world_bounds(bpy.data.objects["headHDmale"])
    face_target = mathutils.Vector(((head_low.x + head_high.x) * 0.5, head_low.y, (head_low.z + head_high.z) * 0.5))
    bpy.ops.object.camera_add()
    camera = bpy.context.active_object
    scene.camera = camera
    for name, target, offset, lens in (
        ("buyer-face.png", face_target, mathutils.Vector((0.25, -1.1, 0.05)), 85.0),
        ("buyer-body.png", mathutils.Vector((0.0, 0.0, 1.7)), mathutils.Vector((1.2, -6.0, 0.2)), 50.0),
        ("buyer-head-side.png", face_target, mathutils.Vector((1.2, -0.3, 0.1)), 85.0),
        ("buyer-head-back.png", face_target, mathutils.Vector((-0.5, 1.2, 0.5)), 85.0),
    ):
        camera.location = target + offset
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = os.path.join(out_dir, name)
        bpy.ops.render.render(write_still=True)
        print("PREVIEW", scene.render.filepath)


def bake_standing_pose() -> None:
    """骨を立ち姿の形にし、メッシュに骨の変形を固めてから骨を消す"""
    rig = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions[STANDING_ACTION_NAME]
    bpy.context.scene.frame_set(STANDING_FRAME)
    for obj in [candidate for candidate in bpy.data.objects if candidate.type == "MESH"]:
        bpy.context.view_layer.objects.active = obj
        for modifier in [candidate for candidate in obj.modifiers if candidate.type == "ARMATURE"]:
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = world
        obj.vertex_groups.clear()
    bpy.data.objects.remove(rig)


def export_glb(out_path: str) -> None:
    """場面を glb に書き出す (画像は glb の中に入れる。動きは入れない)"""
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_animations=False,
        export_skins=True,
    )


def main() -> None:
    """引数の種類に合わせて読み込み・加工・書き出しを行う"""
    args = sys.argv[sys.argv.index("--") + 1:]
    kind, out_path = args[0], args[1]
    if kind == "buyer":
        bake_standing_pose()
        assign_buyer_materials(args[2])
        add_face_features()
    else:
        raise SystemExit("unknown kind: " + kind)
    dump_scene()
    export_glb(out_path)
    print("EXPORTED", out_path)
    if kind == "buyer" and len(args) > 3:
        render_preview(args[3])


main()
