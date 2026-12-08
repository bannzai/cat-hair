"""既製の 3D モデル (OpenGameArt の CC0) を、Godot が Blender 無しで読める glb に書き出す Blender のスクリプト。
.github/workflows/convert-models.yml が GitHub Actions のランナーで実行する (開発マシンでは 3D のアプリを起動しないため。
AGENTS.md「検証方法」)。書き出した glb は assets/models/ に commit し、ゲームはこのスクリプトを実行しない。

使い方: blender -b [<.blend>] -P scripts/assets/convert_models.py -- <種類> <出力の glb> [<入力>...] [<確認の絵の出力先>]
  種類 buyer: <.blend> に NPC male Steve の steve_npc1.blend を渡し、入力に同じ zip を展開したディレクトリを渡す。
              顔と頭の写真のテクスチャを、写真でない単色に差し替える (Steam で売る物に実在の人の顔を出さないため。
              issue #15 で決めた)。単色の顔に唇の形 (と出っ張りの足りない時は鼻) と、頭の上と後ろの髪の色を足し (顔が
              単色の面に見えたため。issue #147)、つばを目の下まで下ろした帽子をかぶせて目元を隠す (単色の顔に貼った目と眉が
              怖く見えたため。issue #154)。立ち姿の動き (idol) の最初の形でメッシュを固め、骨を外す (動かさない置き物のため)
              確認の絵の出力先のディレクトリを渡すと、書き出した後に顔と全身を Cycles で描いた PNG を置く (Godot の CI を
              待たずに形を目視するため)
  種類 buyer_remade: <.blend> を渡さず、入力に MakeHuman の付属の素材 (makehuman_system_assets_cc0.zip) を展開した
              ディレクトリを渡す。Blender の拡張 MPFB で、顔 (目・眉・まつ毛・鼻・口) の形から作られた男性の体に、髪・スーツ・
              靴を着せ、腕を下ろした立ち姿で固めて書き出す (買取業者を体ごと作り直した見た目。issue #157)。肌は写真の
              画像を貼らず、単色の肌に唇の形だけ色を変えた画像を作って貼る (MakeHuman の肌の画像が実在の人の写真から
              作られたかを一次情報で確かめられなかったため。issue #157)。MPFB が Blender 4.2 以上を要るため、apt の
              Blender ではなく Blender の配布物で実行する (.github/workflows/convert-models.yml)
読んだモデルの骨・メッシュ・材質・画像の一覧を標準出力に出す (ゲーム側の大きさを決める材料)。
"""
import importlib
import math
import os
import sys

import bmesh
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
# 写真の代わりに単色にする材質と色 (RGBA。sRGB の 0〜1)。肌は同じ zip の arms2.png の腕の肌に近い明るさの見当。
# 目の材質 (eye.000) は、帽子のつばの陰に沈んだ目の穴に見える暗い肌の色にする (白目が見えると、つばの下から目だけが
# 浮いて怖く見えるため。issue #154)
FACE_SKIN_COLOR = (0.80, 0.62, 0.52, 1.0)
EYE_SHADE_COLOR = (0.20, 0.13, 0.10, 1.0)
BUYER_FLAT_COLORS = {
    "headHDmale.000": FACE_SKIN_COLOR,
    "ear": FACE_SKIN_COLOR,
    "mouth2.000": FACE_SKIN_COLOR,
    "eye.000": EYE_SHADE_COLOR,
}
# 顔に足す部位の材質と色。髪は黒に近い焦げ茶 (服の濃い灰と見分けられる暖色)、唇は肌より赤く暗い色
HAIR_COLOR = (0.09, 0.06, 0.04, 1.0)
LIP_COLOR = (0.62, 0.36, 0.32, 1.0)
FACE_PART_COLORS = {
    "hair": HAIR_COLOR,
    "lip": LIP_COLOR,
    "nose": FACE_SKIN_COLOR,
}
# 帽子 (中折れ帽) の材質と色。フェルトの炭色と、つばの付け根に巻く黒に近い帯
# (0.13 の灰では確認の絵で明るい灰に見え、服より目立ったため、暗くした)
HAT_COLOR = (0.045, 0.045, 0.05, 1.0)
HATBAND_COLOR = (0.012, 0.01, 0.008, 1.0)
# 帽子の物の名前。Godot はこの名前のノードを背の高さの合わせから外す (scripts/mansion/mansion_world.gd の
# TRADER_HAT_NODE。glTF のノードの名前に「.」を入れると Godot が書き換えるため、「.」を含めない)
HAT_OBJECT_NAME = "Hat"
# 帽子の寸法 (blend の単位。1 単位はおよそ 46 cm。上の HAIRLINE_* の説明)。
# 帯の下端 (かぶる高さ) は目の中心から 0.06 上 (人の眉の上 1 cm ほど)。冠は頭のてっぺんより 0.04 (約 2 cm) 高くする
HAT_BAND_RISE = 0.06
HAT_CROWN_RISE = 0.04
# 冠と頭の間の隙間 (約 0.5 cm)。頭の形に沿わせ、これより内に頭の頂点があればめり込みとして止める
HAT_FIT_MARGIN = 0.01
# 冠が頭から浮いて見えない上限 (帯の高さでの冠と頭の隙間。約 2.3 cm)
HAT_MAX_GAP = 0.05
# 帯の高さ (約 2.3 cm) と、冠からの帯の厚み
HAT_BAND_HEIGHT = 0.05
HAT_BAND_THICKNESS = 0.004
# つばの幅と下がる角度 (度) は、前で広く深く下げ、後ろで狭く水平に近づける (中折れ帽のつばを前に折り下げた形)。
# 前のつばの先は、目の中心より下 (下まぶたの高さ) まで下がり、目の高さから水平に見ても目の穴を隠す
HAT_BRIM_WIDTH_FRONT = 0.16
HAT_BRIM_WIDTH_BACK = 0.10
HAT_BRIM_DROOP_FRONT_DEG = 32.0
HAT_BRIM_DROOP_BACK_DEG = 4.0
HAT_BRIM_THICKNESS = 0.012
# 確認の絵で遊ぶ人の目の高さを決める値 (m)。scripts/player/first_person_player.gd の EYE_HEIGHT_M と
# scripts/mansion/mansion_world.gd の TRADER_HEIGHT_M の写し。絵の構図にだけ使い、目元が隠れるかの判定は Godot の
# selfcheck がゲームの値で行う
PREVIEW_PLAYER_EYE_HEIGHT_M = 1.55
PREVIEW_BODY_HEIGHT_M = 1.6
# 作り直した買取業者の確認の絵のカメラの、顔からの横と前への距離 (m)・左右の斜め前の正面からの角度 (度) と水平距離 (m)・
# 全身の水平距離 (m)。scripts/dev/screenshot_props.gd の顔の寄り (横 0.18・TRADER_FACE_DISTANCE_M)・
# TRADER_SIDE_ANGLE_DEG・TRADER_SIDE_DISTANCE_M・TRADER_STAND_DISTANCE_M の写しで、Godot の撮影と同じ構図で見比べるため
PREVIEW_REMADE_FACE_OFFSET_M = (0.18, 0.55)
PREVIEW_REMADE_SIDE_ANGLE_DEG = 45.0  # TRADER_SIDE_ANGLE_DEG の写し
PREVIEW_REMADE_SIDE_DISTANCE_M = 1.0
PREVIEW_REMADE_STAND_DISTANCE_M = 3.0  # TRADER_STAND_DISTANCE_M の写し
# 作り直した買取業者の確認の絵のレンズの焦点距離 (mm)。寄り・斜めは 50 (人の見え方に近い標準)、全身は 35 (3 m から
# 頭から足までが画面に収まる広さ)
PREVIEW_REMADE_LENS_MM = 50.0
PREVIEW_REMADE_STAND_LENS_MM = 35.0
# 布・肌・髪の艶の強さ。どれも光沢が少ないため、Principled BSDF の既定の 0.5 より艶を消す
MATTE_ROUGHNESS = 0.8
# 冠とつばを周りに分ける数 (64 は、顔の寄りの撮影で冠の輪郭が角張って見えない数)
HAT_SEGMENTS = 64
# 冠の形を測る高さの段の数 (帯の高さから頭のてっぺんまで。頭の丸みに沿わせ、段の間で頭がはみ出さない数)
HAT_CROWN_RINGS = 8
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

# 作り直した買取業者 (buyer_remade) に着せる素材。(物の名前, 素材のディレクトリからの .mhclo のパス, MPFB の種類,
# 貼る画像の素材のディレクトリからのパス, 透ける所を切り抜くか)。物の名前は Godot が見分ける名前 (Hair は
# scripts/mansion/mansion_world.gd の背の高さの合わせから外す)。どれも付属の素材の一覧で License が CC0 の物で、
# 画像を開いて人の顔や肌の写真が入っていないことを見た物 (issue #157。見た結果は assets/CREDITS.md)。
# 目は low-poly (話しかける距離で目の丸みが角張って見えない程度の面の数)、眉は eyebrow001 (細く真面目な形)、
# 髪は short02 (短い茶色の髪。帽子の見た目の髪の色に近い)、靴は shoes04 (黒い革の紐靴。スーツに合う)
REMADE_PARTS = (
    ("Eyes", "eyes/low-poly/low-poly.mhclo", "Eyes", "eyes/materials/brown_eye.png", False),
    ("Eyebrows", "eyebrows/eyebrow001/eyebrow001.mhclo", "Eyebrows", "eyebrows/eyebrow001/eyebrow001.png", True),
    ("Eyelashes", "eyelashes/eyelashes01/eyelashes01.mhclo", "Eyelashes", "eyelashes/eyelashes01/eyelashes01.png", True),
    ("Hair", "hair/short02/short02.mhclo", "Hair", "hair/short02/short02_diffuse.png", True),
    ("Suit", "clothes/male_elegantsuit01/male_elegantsuit01.mhclo", "Clothes",
     "clothes/male_elegantsuit01/male_elegantsuit01_diffuse.png", False),
    ("Shoes", "clothes/shoes04/shoes04.mhclo", "Clothes", "clothes/shoes04/shoes04_diffuse.png", False),
)
# 体の物の名前 (Godot の selfcheck が肌の材質を探す所)
REMADE_BODY_NAME = "Body"
# 体の macro (MPFB の 0〜1 の値)。gender 1.0 は男性、ほかは MPFB の既定 (0.5。平均の年齢・体格・背の高さ)
REMADE_GENDER = 1.0
# 肌と唇の色 (sRGB の 0〜1)。肌は帽子の見た目の顔 (FACE_SKIN_COLOR) と同じ、唇はその見た目の唇 (LIP_COLOR) と同じ
# にし、2 つの見た目で肌の色が違って見えないようにする
REMADE_SKIN_COLOR = FACE_SKIN_COLOR
REMADE_LIP_COLOR = LIP_COLOR
# 作る肌の画像の一辺 (px)。唇の型 (MPFB の data/textures/mpfb_lips.jpg。2048 四方) の半分で、唇の縁が話しかける
# 距離で段々に見えない大きさ
REMADE_SKIN_TEXTURE_SIZE = 1024
# 腕を下ろす角度。上腕 (upperarm01) を、真下から外へこの角度 (度) だけ開いた向きにする (体の横に腕を下ろし、
# スーツの袖が胴にめり込まない開き)
REMADE_ARM_OPEN_DEG = 12.0
# 透ける所を切り抜く境目 (画像の透明度。glTF の alphaCutoff の既定と同じ 0.5)
REMADE_ALPHA_CUTOFF = 0.5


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
        bsdf.inputs["Roughness"].default_value = MATTE_ROUGHNESS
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
    bsdf.inputs["Roughness"].default_value = MATTE_ROUGHNESS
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


def add_face_features() -> float:
    """単色の顔に、唇 (と出っ張りの足りない時は鼻) の形を足し、頭の上と後ろの面を髪の色にする。位置は目の材質の物の
    範囲と、顔の前から当てた線で測った面から決める。目の中心の高さを返す。
    目と眉の形は足さない (帽子のつばの陰に隠すため。issue #154)"""
    materials = {name: flat_material(name, color) for name, color in FACE_PART_COLORS.items()}
    eyes = sorted([obj for obj in bpy.data.objects if obj.type == "MESH" and obj.name.startswith("eye.")],
                  key=lambda obj: obj.location.x)
    if len(eyes) != 2:
        raise SystemExit("expected 2 eye objects, found %d" % len(eyes))
    eye_bounds = [world_bounds(eye) for eye in eyes]
    eye_z = sum((low.z + high.z) * 0.5 for low, high in eye_bounds) / 2.0
    face_front_y = min(low.y for low, _high in eye_bounds)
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
    return eye_z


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


def head_radius(center: mathutils.Vector, direction: mathutils.Vector, z: float) -> float:
    """高さ z で、center の真上の軸から水平な向き direction に、頭 (帽子より前に置いた物) の外の面までの距離を返す。
    外から軸へ線を当てて最初に当たる所を測り、当たらなければ 0"""
    # 線を当て始める所は軸から 1 単位 (約 46 cm) 外。頭の半径 (約 0.2 単位) より十分外
    hit, location, _normal, _index, _obj, _matrix = bpy.context.scene.ray_cast(
        bpy.context.evaluated_depsgraph_get(), mathutils.Vector((center.x, center.y, z)) + direction * 1.0, -direction
    )
    if not hit:
        return 0.0
    return (location.xy - center.xy).length


def hat_fit(eye_z: float) -> dict:
    """帽子の冠を頭の形に沿わせる寸法を測って返す。冠の帯の下端の高さ (band_z)・冠の上端 (top_z)・軸の位置 (center)・
    向きごとの段ごとの半径 (rings: [(高さ, [半径...])...])"""
    band_z = eye_z + HAT_BAND_RISE
    above = [obj.matrix_world @ vertex.co for obj in bpy.data.objects if obj.type == "MESH" for vertex in obj.data.vertices
             if (obj.matrix_world @ vertex.co).z >= band_z]
    center = mathutils.Vector(((min(p.x for p in above) + max(p.x for p in above)) * 0.5,
                               (min(p.y for p in above) + max(p.y for p in above)) * 0.5, band_z))
    head_top = max(p.z for p in above)
    top_z = head_top + HAT_CROWN_RISE
    directions = [mathutils.Vector((math.cos(2.0 * math.pi * i / HAT_SEGMENTS),
                                    math.sin(2.0 * math.pi * i / HAT_SEGMENTS), 0.0)) for i in range(HAT_SEGMENTS)]
    heights = [band_z + (head_top - band_z) * step / HAT_CROWN_RINGS for step in range(HAT_CROWN_RINGS)]
    # 向きごと・段ごとに、その高さで頭の外の面までの距離を測る
    measured = [[head_radius(center, direction, z) for z in heights] for direction in directions]
    # 線の当たらない向きの間にある頂点も冠の内に入れる。頂点の両隣の向きの段を、頂点までの距離を向きの間の弦で
    # 縮む分 (cos(π / HAT_SEGMENTS)) だけ広げた値まで上げる
    for point in above:
        offset = point.xy - center.xy
        slot = (math.atan2(offset.y, offset.x) % (2.0 * math.pi)) / (2.0 * math.pi) * HAT_SEGMENTS
        for index in (int(math.floor(slot)) % HAT_SEGMENTS, int(math.ceil(slot)) % HAT_SEGMENTS):
            for level, z in enumerate(heights):
                if point.z >= z:
                    measured[index][level] = max(measured[index][level],
                                                 offset.length / math.cos(math.pi / HAT_SEGMENTS))
    base = [max(profile) + HAT_FIT_MARGIN for profile in measured]
    # 隣の向きより大きく凹んだ所を均して、冠の輪郭を滑らかにする (均した値が測った値を下回る所は測った値)
    base = [max(base[i], (base[i - 1] + base[i] + base[(i + 1) % HAT_SEGMENTS]) / 3.0) for i in range(HAT_SEGMENTS)]
    # 冠は帯の高さの輪郭から上へ少しずつ細め (冠の肩で 0.88 倍)、頭の丸みには沿わせない (中折れ帽の冠の形)。
    # 細めた半径より頭が張り出す段は、1 つ下の段より上の頭に隙間を足した半径まで広げる (段の間を線で結んでも、
    # 段の間の頭がはみ出さないため)
    shoulder_z = head_top + HAT_CROWN_RISE * 0.4
    rings = []
    for level, z in enumerate(heights):
        rings.append((z, [max(base[i] * (1.0 - 0.12 * (z - band_z) / (shoulder_z - band_z)),
                              max(measured[i][max(level - 1, 0):]) + HAT_FIT_MARGIN) for i in range(HAT_SEGMENTS)]))
    # 頭のてっぺんより上は、帯の高さの輪郭を縮めた形で閉じる (冠の肩と天井)
    for z, scale in ((shoulder_z, 0.88), (top_z, 0.62)):
        rings.append((z, [radius * scale for radius in base]))
    return {"band_z": band_z, "top_z": top_z, "center": center, "directions": directions, "rings": rings,
            "band_head": [profile[0] for profile in measured]}


def crown_radius_at(fit: dict, index: int, z: float) -> float:
    """向き index・高さ z での冠の半径 (段の間は線で結ぶ)。冠の高さの外は 0"""
    rings = fit["rings"]
    for (low_z, low_radii), (high_z, high_radii) in zip(rings, rings[1:]):
        if low_z <= z <= high_z:
            return low_radii[index] + (high_radii[index] - low_radii[index]) * (z - low_z) / (high_z - low_z)
    return 0.0


def check_hat_fit(fit: dict) -> None:
    """冠が頭にめり込まず (帯より上の頂点がどれも冠の内にある)、浮いていない (帯の高さで冠と頭の隙間が HAT_MAX_GAP
    以下) かを確かめ、外れたら止める"""
    center = fit["center"]
    inside = 0
    outside = []
    for obj in [candidate for candidate in bpy.data.objects if candidate.type == "MESH"]:
        for vertex in obj.data.vertices:
            point = obj.matrix_world @ vertex.co
            if point.z < fit["band_z"]:
                continue
            offset = point.xy - center.xy
            slot = (math.atan2(offset.y, offset.x) % (2.0 * math.pi)) / (2.0 * math.pi) * HAT_SEGMENTS
            # 向きの間の頂点は、両隣の向きの半径の小さい方を、向きの間の弦で縮む分だけ縮めた値と比べる
            limit = min(crown_radius_at(fit, int(math.floor(slot)) % HAT_SEGMENTS, point.z),
                        crown_radius_at(fit, int(math.ceil(slot)) % HAT_SEGMENTS, point.z)) * math.cos(math.pi / HAT_SEGMENTS)
            if offset.length > limit:
                outside.append((obj.name, round(offset.length - limit, 4)))
            else:
                inside += 1
    gaps = [radius - head for radius, head in zip(fit["rings"][0][1], fit["band_head"]) if head > 0.0]
    # はみ出した頂点は、ログで場所の見当が付く先頭の 10 個だけ出す
    print("HAT fit inside", inside, "outside", outside[:10], "band gap min", round(min(gaps), 4), "max", round(max(gaps), 4),
          "band_z", round(fit["band_z"], 4), "top_z", round(fit["top_z"], 4))
    if outside:
        raise SystemExit("hat crown cuts into the head at %d vertices" % len(outside))
    if len(gaps) != HAT_SEGMENTS or max(gaps) > HAT_MAX_GAP:
        raise SystemExit("hat crown floats off the head (gap %.4f, measured %d)" % (max(gaps), len(gaps)))


def brim_shape(direction: mathutils.Vector) -> tuple:
    """向き direction のつばの幅と下がる角度 (rad)。顔の前 (-Y) ほど広く深く下げる"""
    front = max(0.0, -direction.y)
    width = HAT_BRIM_WIDTH_BACK + (HAT_BRIM_WIDTH_FRONT - HAT_BRIM_WIDTH_BACK) * front
    droop = HAT_BRIM_DROOP_BACK_DEG + (HAT_BRIM_DROOP_FRONT_DEG - HAT_BRIM_DROOP_BACK_DEG) * front
    return width, math.radians(droop)


def add_hat(eye_z: float) -> None:
    """頭の形に沿う冠と、前を目の下まで折り下げたつばと、帯の帽子を 1 つの物 (HAT_OBJECT_NAME) として足す"""
    fit = hat_fit(eye_z)
    check_hat_fit(fit)
    center = fit["center"]
    directions = fit["directions"]
    count = HAT_SEGMENTS
    mesh = bpy.data.meshes.new(HAT_OBJECT_NAME)
    hat = bpy.data.objects.new(HAT_OBJECT_NAME, mesh)
    bpy.context.scene.collection.objects.link(hat)
    for material in (flat_material("hat", HAT_COLOR), flat_material("hatband", HATBAND_COLOR)):
        # 冠は 1 枚の面のため、内側から見ても描く (glTF の doubleSided。Godot は裏の面を描かない)
        material.use_backface_culling = False
        mesh.materials.append(material)
    bm = bmesh.new()

    def ring(z: float, radii: list, outward: float = 0.0) -> list:
        """高さ z に、向きごとの半径 radii に outward を足した所へ頂点の輪を作り、頂点の一覧を返す"""
        return [bm.verts.new(center.xy.to_3d() + directions[i] * (radii[i] + outward) + mathutils.Vector((0.0, 0.0, z)))
                for i in range(count)]

    def bridge(lower: list, upper: list, material_index: int) -> list:
        """頂点の輪 lower と upper の間を、材質 material_index の滑らかな四角の面でつなぎ、作った面を返す"""
        faces = [bm.faces.new((lower[i], lower[(i + 1) % count], upper[(i + 1) % count], upper[i])) for i in range(count)]
        for face in faces:
            face.material_index = material_index
            face.smooth = True
        return faces

    crown = [ring(z, radii) for z, radii in fit["rings"]]
    for lower, upper in zip(crown, crown[1:]):
        bridge(lower, upper, 0)
    top = bm.verts.new(mathutils.Vector((center.x, center.y, fit["top_z"] - 0.01)))
    for i in range(count):
        bm.faces.new((crown[-1][i], crown[-1][(i + 1) % count], top)).smooth = True
    # 帯は冠の下端から HAT_BAND_HEIGHT の高さまで、冠より少し外に巻く
    band_top_z = fit["band_z"] + HAT_BAND_HEIGHT
    bridge(ring(fit["band_z"], fit["rings"][0][1], HAT_BAND_THICKNESS),
           ring(band_top_z, [crown_radius_at(fit, i, band_top_z) for i in range(count)], HAT_BAND_THICKNESS), 1)
    # つばは、冠の下端から外へ、上の面・先の縁・下の面を持つ厚みのある板にする (裏から見ても透けないため)。
    # 中ほどの段を少し浅くし、先へ行くほど下がる反りを付ける
    base = fit["rings"][0][1]
    top_rings = []
    for share, bend in ((0.0, 0.0), (0.5, 0.8), (1.0, 1.0)):
        verts = []
        for i in range(count):
            width, droop = brim_shape(directions[i])
            # 付け根は冠の面より 0.002 (約 1 mm) 内に入れ、冠とつばの間に隙間を見せない
            verts.append(bm.verts.new(center.xy.to_3d() + directions[i] * (base[i] - 0.002 + width * share)
                                      + mathutils.Vector((0.0, 0.0, fit["band_z"] - math.tan(droop) * width * share * bend))))
        top_rings.append(verts)
    bottom_rings = [[bm.verts.new(vert.co - mathutils.Vector((0.0, 0.0, HAT_BRIM_THICKNESS))) for vert in verts]
                    for verts in top_rings]
    brim = [face for rings in (top_rings, bottom_rings) for lower, upper in zip(rings, rings[1:])
            for face in bridge(lower, upper, 0)]
    brim += bridge(bottom_rings[-1], top_rings[-1], 0) + bridge(bottom_rings[0], top_rings[0], 0)
    # 冠と帯の面は外を向く順に頂点を並べてある。閉じた板のつばの面だけを外へ向け直す (冠まで向け直すと、開いた冠の
    # 一部の面が内を向き、確認の絵で冠に黒い斑が出た)
    bmesh.ops.recalc_face_normals(bm, faces=brim)
    bm.to_mesh(mesh)
    bm.free()
    bpy.context.view_layer.update()
    low, high = world_bounds(hat)
    print("HAT bounds", tuple(round(axis, 4) for axis in low), tuple(round(axis, 4) for axis in high))


def eye_points() -> list:
    """目の穴 (目の材質の物) ごとの、前の面の中心と上下左右の端の点 (目元が隠れるかを確かめる所)"""
    points = []
    for eye in [obj for obj in bpy.data.objects if obj.type == "MESH" and obj.name.startswith("eye.")]:
        low, high = world_bounds(eye)
        middle = (low + high) * 0.5
        for dx, dz in ((0.0, 0.0), (0.0, 1.0), (0.0, -1.0), (-1.0, 0.0), (1.0, 0.0)):
            points.append(("%s(%+d,%+d)" % (eye.name, dx, dz),
                           mathutils.Vector((middle.x + (high.x - low.x) * 0.5 * dx, low.y,
                                             middle.z + (high.z - low.z) * 0.5 * dz))))
    return points


def report_occlusion(name: str, camera: mathutils.Vector) -> None:
    """カメラの位置から目元の各点と口へ線を当て、最初に当たった物の名前を出す (目元は帽子、口は唇か顔に当たるのが狙い。
    Godot の selfcheck が遊ぶ人の目の位置から同じことを確かめる)"""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for label, point in eye_points() + [("lip", bpy.data.objects["lip.upper"].location)]:
        direction = point - camera
        hit, _location, _normal, _index, obj, _matrix = bpy.context.scene.ray_cast(
            depsgraph, camera, direction.normalized(), distance=direction.length + 0.01
        )
        print("OCCLUSION", name, label, obj.name if hit else None)


def setup_preview_render() -> bpy.types.Scene:
    """確認の絵を Cycles (CPU) で描く設定にし、灯りを置いて、その場面を返す"""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    # 32 は肌と髪の面の粒が目視の邪魔にならず、ランナーで 1 枚 1 分以内に描ける見当
    scene.cycles.samples = 32
    # 640 四方は、顔の寄りで唇と帽子の形が見分けられ、7 枚を描く時間がランナーで数分に収まる大きさ
    scene.render.resolution_x = 640
    scene.render.resolution_y = 640
    scene.render.resolution_percentage = 100
    # 灯りは真上に近い前から当てる (屋敷の天井の灯りの見当。つばの陰が顔に落ちるかを見る)
    bpy.ops.object.light_add(type="SUN", location=(1.0, -3.0, 4.0))
    # 強さ 3 は、肌が白く飛ばず鼻の下に影が出る見当 (確認の絵を見て決めた)
    bpy.context.active_object.data.energy = 3.0
    bpy.context.active_object.rotation_euler = (0.5, 0.1, 0.3)
    return scene


def render_preview(out_dir: str, eye_z: float) -> None:
    """帽子をかぶった頭を、目の高さの正面・遊ぶ人の目の高さの正面と左右の斜め前・横・後ろと、全身を Cycles (CPU) で
    描き、out_dir に buyer-<向き>.png を置く。目の高さの正面・遊ぶ人の目の高さの正面と斜めは、目元と口へ線を当てた
    結果も出す"""
    scene = setup_preview_render()
    floor_z = min(world_bounds(obj)[0].z for obj in bpy.data.objects if obj.type == "MESH" and obj.name != HAT_OBJECT_NAME)
    head_low, head_high = world_bounds(bpy.data.objects["headHDmale"])
    meter = (head_high.z - floor_z) / PREVIEW_BODY_HEIGHT_M
    player_eye_z = floor_z + PREVIEW_PLAYER_EYE_HEIGHT_M * meter
    face = mathutils.Vector(((head_low.x + head_high.x) * 0.5, head_low.y, eye_z - 0.05))
    bpy.ops.object.camera_add()
    camera = bpy.context.active_object
    scene.camera = camera
    side = math.radians(45.0)
    for name, location, target, lens in (
        ("buyer-face.png", mathutils.Vector((face.x + 0.2, face.y - 1.2, eye_z)), face, 70.0),
        ("buyer-talk.png", mathutils.Vector((face.x, face.y - 2.0 * meter, player_eye_z)), face, 120.0),
        ("buyer-left.png", face + mathutils.Vector((-math.sin(side), -math.cos(side), 0.0)) * 1.0 * meter
         + mathutils.Vector((0.0, 0.0, player_eye_z - face.z)), face, 85.0),
        ("buyer-right.png", face + mathutils.Vector((math.sin(side), -math.cos(side), 0.0)) * 1.0 * meter
         + mathutils.Vector((0.0, 0.0, player_eye_z - face.z)), face, 85.0),
        ("buyer-head-side.png", face + mathutils.Vector((1.3, 0.25, 0.05)), face + mathutils.Vector((0.0, 0.25, 0.0)), 70.0),
        ("buyer-head-back.png", face + mathutils.Vector((-0.5, 1.4, 0.5)), face + mathutils.Vector((0.0, 0.25, 0.0)), 70.0),
        ("buyer-body.png", mathutils.Vector((1.2, -6.0, 1.9)), mathutils.Vector((0.0, 0.0, 1.7)), 50.0),
    ):
        camera.location = location
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        if name in ("buyer-face.png", "buyer-talk.png", "buyer-left.png", "buyer-right.png"):
            report_occlusion(name, location)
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


def mpfb_service(module_suffix: str, name: str):
    """拡張として入れた MPFB の、モジュール名が module_suffix で終わるモジュールの name を返す (拡張のモジュールは
    bl_ext.<リポジトリ>.mpfb の下に入り、リポジトリの名前が入れ方で変わるため。MPFB の script_samples と同じ探し方)"""
    for module_name in list(sys.modules):
        if module_name.endswith(module_suffix):
            return getattr(importlib.import_module(module_name), name)
    raise SystemExit("MPFB module not found: " + module_suffix)


def textured_material(name: str, image_path: str, alpha_clip: bool) -> bpy.types.Material:
    """image_path の画像を色に貼った艶の少ない材質を作って返す。alpha_clip なら画像の透明度が REMADE_ALPHA_CUTOFF
    未満の所を切り抜く (glTF の書き出しが alphaMode MASK と読む 1 - (透明度 < 境目) の形でつなぐ)"""
    material = bpy.data.materials.new(name)
    bsdf = principled_material(material)
    bsdf.inputs["Roughness"].default_value = MATTE_ROUGHNESS
    image = bpy.data.images.load(image_path)
    image.pack()
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    texture_node = nodes.new("ShaderNodeTexImage")
    texture_node.image = image
    links.new(texture_node.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_clip:
        less = nodes.new("ShaderNodeMath")
        less.operation = "LESS_THAN"
        less.inputs[1].default_value = REMADE_ALPHA_CUTOFF
        links.new(texture_node.outputs["Alpha"], less.inputs[0])
        invert = nodes.new("ShaderNodeMath")
        invert.operation = "SUBTRACT"
        invert.inputs[0].default_value = 1.0
        links.new(less.outputs["Value"], invert.inputs[1])
        links.new(invert.outputs["Value"], bsdf.inputs["Alpha"])
        # 髪・眉・まつ毛の板は裏からも見えるため両面にする
        material.use_backface_culling = False
    print("TEXTURE", name, image_path)
    return material


def remade_skin_material() -> bpy.types.Material:
    """単色の肌 (REMADE_SKIN_COLOR) に、MPFB の唇の型 (data/textures/mpfb_lips.jpg。体の UV で唇の所が白い画像) の
    所だけ唇の色を混ぜた画像を作り、それを貼った肌の材質を返す (写真の肌の画像を使わないため)"""
    mask = bpy.data.images.load(
        mpfb_service("mpfb.services.locationservice", "LocationService").get_mpfb_data("textures/mpfb_lips.jpg"))
    mask.scale(REMADE_SKIN_TEXTURE_SIZE, REMADE_SKIN_TEXTURE_SIZE)
    mask_pixels = list(mask.pixels)
    skin = bpy.data.images.new("skin", REMADE_SKIN_TEXTURE_SIZE, REMADE_SKIN_TEXTURE_SIZE)
    pixels = []
    for index in range(0, len(mask_pixels), 4):
        weight = mask_pixels[index]
        pixels.extend(REMADE_SKIN_COLOR[channel] * (1.0 - weight) + REMADE_LIP_COLOR[channel] * weight
                      for channel in range(3))
        pixels.append(1.0)
    skin.pixels = pixels
    skin.pack()
    bpy.data.images.remove(mask)
    material = bpy.data.materials.new("skin")
    bsdf = principled_material(material)
    bsdf.inputs["Roughness"].default_value = MATTE_ROUGHNESS
    texture_node = material.node_tree.nodes.new("ShaderNodeTexImage")
    texture_node.image = skin
    material.node_tree.links.new(texture_node.outputs["Color"], bsdf.inputs["Base Color"])
    print("SKIN generated", REMADE_SKIN_TEXTURE_SIZE)
    return material


def lower_arms(rig: bpy.types.Object) -> None:
    """骨 rig の左右の上腕を、真下から外へ REMADE_ARM_OPEN_DEG だけ開いた向きに回す (MPFB の体は腕を横に
    伸ばした形で作られ、付属の立ち姿の型も腕を横に伸ばした形だけのため)"""
    for side in ("L", "R"):
        bone = rig.data.bones["upperarm01." + side]
        rest_direction = (bone.tail_local - bone.head_local).normalized()
        # 外へ開く向きは、横に伸ばした上腕の先が向く X の側
        open_rad = math.radians(REMADE_ARM_OPEN_DEG)
        target = mathutils.Vector((math.copysign(math.sin(open_rad), rest_direction.x), 0.0, -math.cos(open_rad)))
        rest_basis = bone.matrix_local.to_3x3()
        pose_bone = rig.pose.bones["upperarm01." + side]
        pose_bone.rotation_mode = "QUATERNION"
        pose_bone.rotation_quaternion = (
            rest_basis.inverted() @ rest_direction.rotation_difference(target).to_matrix() @ rest_basis
        ).to_quaternion()
        print("ARM", side, "rest", tuple(round(value, 3) for value in rest_direction), "target",
              tuple(round(value, 3) for value in target))
    bpy.context.view_layer.update()


def freeze_meshes(rig: bpy.types.Object) -> None:
    """骨・隠す所の modifier (服の下の体と補助の形を消す mask) を含め、各メッシュを今の形で固め、骨を消す
    (動かさない置き物のため。bake_standing_pose と同じ)"""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in [candidate for candidate in bpy.data.objects if candidate.type == "MESH"]:
        print("MODIFIERS", obj.name, [(modifier.type, modifier.name) for modifier in obj.modifiers])
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph), preserve_all_data_layers=True,
                                               depsgraph=depsgraph)
        world = obj.matrix_world.copy()
        obj.modifiers.clear()
        obj.data = mesh
        obj.parent = None
        obj.matrix_world = world
        obj.vertex_groups.clear()
        obj.shape_key_clear()
    bpy.data.objects.remove(rig)


def build_remade_buyer(assets_dir: str) -> None:
    """MakeHuman の付属の素材のディレクトリ assets_dir から、作り直した買取業者を場面に作る (場面は空から始める)"""
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj)
    human_service = mpfb_service("mpfb.services.humanservice", "HumanService")
    macro = mpfb_service("mpfb.services.targetservice", "TargetService").get_default_macro_info_dict()
    macro["gender"] = REMADE_GENDER
    basemesh = human_service.create_human(macro_detail_dict=macro)
    human_service.add_builtin_rig(basemesh, "default")
    parts = {}
    for name, mhclo, asset_type, image, alpha_clip in REMADE_PARTS:
        part = human_service.add_mhclo_asset(os.path.join(assets_dir, mhclo), basemesh, asset_type=asset_type,
                                             subdiv_levels=0)
        part.name = name
        parts[name] = (part, os.path.join(assets_dir, image), alpha_clip)
    rig = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    lower_arms(rig)
    for obj in [candidate for candidate in bpy.data.objects if candidate.type == "MESH" and candidate != basemesh
                and candidate.name not in parts]:
        print("REMOVE helper object", obj.name)
        bpy.data.objects.remove(obj)
    freeze_meshes(rig)
    basemesh.name = REMADE_BODY_NAME
    # 材質は形を固めた後に作る (MPFB が素材を足す時に、どの物にも付いていない材質を消すため。CI で実測)
    materials = [(basemesh, remade_skin_material())] + [
        (part, textured_material(name.lower(), image, alpha_clip)) for name, (part, image, alpha_clip) in parts.items()
    ]
    for obj, material in materials:
        obj.data.materials.clear()
        obj.data.materials.append(material)
        for polygon in obj.data.polygons:
            polygon.material_index = 0
            polygon.use_smooth = True


def render_remade_preview(out_dir: str) -> None:
    """作り直した買取業者の顔の寄り・遊ぶ人の目の高さからの左右の斜め前・正面 3 m の全身を Cycles (CPU) で描き、
    out_dir に buyer_remade-<向き>.png を置く (構図は Godot の撮影 scripts/dev/screenshot_props.gd に合わせる)"""
    scene = setup_preview_render()
    body_low, body_high = world_bounds(bpy.data.objects[REMADE_BODY_NAME])
    eyes_low, eyes_high = world_bounds(bpy.data.objects["Eyes"])
    meter = (body_high.z - body_low.z) / PREVIEW_BODY_HEIGHT_M
    player_eye_z = body_low.z + PREVIEW_PLAYER_EYE_HEIGHT_M * meter
    face = (eyes_low + eyes_high) * 0.5
    bpy.ops.object.camera_add()
    camera = bpy.context.active_object
    scene.camera = camera
    side = math.radians(PREVIEW_REMADE_SIDE_ANGLE_DEG)
    face_side_m, face_front_m = PREVIEW_REMADE_FACE_OFFSET_M
    for name, location, target, lens in (
        ("buyer_remade-face.png", face + mathutils.Vector((face_side_m, -face_front_m, 0.0)) * meter, face,
         PREVIEW_REMADE_LENS_MM),
        ("buyer_remade-left.png", face + mathutils.Vector((-math.sin(side), -math.cos(side), 0.0))
         * PREVIEW_REMADE_SIDE_DISTANCE_M * meter + mathutils.Vector((0.0, 0.0, player_eye_z - face.z)), face,
         PREVIEW_REMADE_LENS_MM),
        ("buyer_remade-right.png", face + mathutils.Vector((math.sin(side), -math.cos(side), 0.0))
         * PREVIEW_REMADE_SIDE_DISTANCE_M * meter + mathutils.Vector((0.0, 0.0, player_eye_z - face.z)), face,
         PREVIEW_REMADE_LENS_MM),
        ("buyer_remade-stand.png",
         mathutils.Vector((face.x, face.y - PREVIEW_REMADE_STAND_DISTANCE_M * meter, player_eye_z)),
         mathutils.Vector((face.x, face.y, (body_low.z + body_high.z) * 0.5)), PREVIEW_REMADE_STAND_LENS_MM),
    ):
        camera.location = location
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = os.path.join(out_dir, name)
        bpy.ops.render.render(write_still=True)
        print("PREVIEW", scene.render.filepath)


def main() -> None:
    """引数の種類に合わせて読み込み・加工・書き出しを行う"""
    args = sys.argv[sys.argv.index("--") + 1:]
    kind, out_path = args[0], args[1]
    if kind == "buyer":
        bake_standing_pose()
        assign_buyer_materials(args[2])
        eye_z = add_face_features()
        add_hat(eye_z)
    elif kind == "buyer_remade":
        build_remade_buyer(args[2])
    else:
        raise SystemExit("unknown kind: " + kind)
    dump_scene()
    export_glb(out_path)
    print("EXPORTED", out_path)
    if kind == "buyer" and len(args) > 3:
        render_preview(args[3], eye_z)
    if kind == "buyer_remade" and len(args) > 3:
        render_remade_preview(args[3])


main()
