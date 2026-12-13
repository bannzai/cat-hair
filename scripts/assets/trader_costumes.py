"""裏口の買取業者。厚手の布、木彫りの面、旅装を、メートル単位で造形する。"""

import math

import bpy
from mathutils import Vector


# 候補の材質の色 (名前と、flat_material が Principled BSDF の Base Color に入れる RGB)。値は PR #164 で 3 案の
# 狙い (PR #164 本文「見比べる3案」の深い青緑の頭巾・象牙色の面・赤い前掛け・茄子色の外套) に合わせて置いたもので、
# 値ごとの記録は無い。この値で書き出した glb と屋敷での撮影 (PR #164 本文「屋敷での比較」) を owner が見比べるため、
# 変えると見比べた候補と別物になる
COLORS = {'ink': (.038, .037, .051), 'leather': (.096, .049, .034),
          'sea': (.072, .207, .192), 'teal': (.027, .105, .106),
          'brick': (.335, .060, .043), 'copper': (.265, .13, .065),
          'gold': (.65, .383, .116), 'ivory': (.79, .64, .44),
          'oat': (.52, .399, .278), 'aubergine': (.106, .065, .102),
          'skin': (.63, .36, .237), 'lip': (.24, .068, .053),
          'shadow': (.039, .049, .047)}


def mesh(name, vertices, faces, material):
    """服や装飾の面をつなぎ、単色の材質で滑らかに仕上げる。"""
    mesh_data = bpy.data.meshes.new(name)
    mesh_data.from_pydata(vertices, [], faces)
    mesh_data.update()
    obj = bpy.data.objects.new(name, mesh_data)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    for polygon in mesh_data.polygons:
        polygon.use_smooth = True
    return obj


def cloth(name, sections, material, pleats=0.0):
    """高さ・左右幅・奥行き・前後のずれの断面をつなぐ。ひだは裾で深く肩で消える。"""
    sides = 48  # 顔の寄りでも縁を丸く見せ、布のひだを一周に八つ取る。
    vertices = []
    for level, (z, width, depth, center_y) in enumerate(sections):
        for side in range(sides):
            angle = math.tau * side / sides
            fold = 1 + pleats * math.cos(8 * angle) * (1 - level / (len(sections) - 1))
            vertices.append((width * math.cos(angle) * fold, center_y + depth * math.sin(angle) * fold, z))
    faces = [tuple(reversed(range(sides)))]
    for row in range(len(sections) - 1):
        for side in range(sides):
            vertex_index = row * sides + side
            next_vertex_index = row * sides + (side + 1) % sides
            faces.append((vertex_index, next_vertex_index, next_vertex_index + sides, vertex_index + sides))
    faces.append(tuple(range(len(vertices) - sides, len(vertices))))
    return mesh(name, vertices, faces, material)


def oval(name, center, radii, material):
    """丸みのある靴や手袋、金具を作る。"""
    # 分割は Blender の既定 (segments 32・ring_count 16。bpy.ops.mesh.primitive_uv_sphere_add) から縦の段だけ増やした
    # 値。選んだ理由の記録は無く、PR #164 で owner に見せた glb はこの分割で書き出したため、そのまま使う
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    obj.data.materials.append(material)
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    return obj


def stroke(name, points, radius, material):
    """顔に塗られた細い線や布の玉縁を、丸い断面の滑らかな曲線で描く。"""
    curve = bpy.data.curves.new(name, 'CURVE')
    curve.dimensions = '3D'
    # 曲線の分割は Blender の既定 (bpy.types.Curve の resolution_u 12・bevel_resolution 4) より粗い。選んだ理由の
    # 記録は無く、PR #164 で owner に見せた glb はこの分割で書き出したため、そのまま使う
    curve.resolution_u = 8
    curve.bevel_depth = radius
    curve.bevel_resolution = 3
    curve.use_fill_caps = True
    spline = curve.splines.new('BEZIER')
    spline.bezier_points.add(len(points) - 1)
    for point, position in zip(spline.bezier_points, points):
        point.co = position
        point.handle_left_type = point.handle_right_type = 'AUTO'
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    # ゲーム側はメッシュの境界で接地と名札の高さを求める。
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target='MESH')


def ear(name, side, bottom, tip, material, inset):
    """頭巾と面の耳。手前を二面に折り、内側には一回り小さい色面を張る。"""
    # 耳の手前は -Y。左右で面の表裏をそろえる。
    mesh(name, [(side * .039, -.054, bottom), (side * .145, -.047, bottom - .015),
                (side * .137, -.025, tip), (side * .102, -.087, bottom + .032),
                (side * .096, .017, bottom + .024)],
         [face if side == 1 else face[::-1]
          for face in [(0, 3, 2), (3, 1, 2), (0, 1, 3), (1, 4, 2), (4, 0, 2), (0, 4, 1)]], material)
    mesh(name + 'Lining', [(side * .074, -.082, bottom + .014), (side * .131, -.061, bottom + .001),
                           (side * .132, -.042, tip - .024), (side * .103, -.091, bottom + .031)],
         [(0, 3, 2), (3, 1, 2)] if side == 1 else [(2, 3, 0), (2, 1, 3)], inset)


def sleeve(name, shoulder, cuff, width, material):
    """曲げた腕の肩から手首へ袖を通す。"""
    direction = Vector(cuff) - Vector(shoulder)
    oval(name, (Vector(cuff) + Vector(shoulder)) / 2,
         (width, width, direction.length / 2 + width * .48), material
         ).rotation_euler = direction.to_track_quat('Z', 'Y').to_euler()


def footwear(palette):
    """ずらして踏み出した足と、甲を覆う革靴。靴底の中央を床に合わせる。"""
    for side in (-1, 1):
        x, y = .103 * side, .027 * side
        oval('Trouser', (x, y, .40), (.079, .080, .34), palette['ink'])
        oval('Boot', (x, y, .135), (.076, .090, .130), palette['leather'])
        oval('Toe', (x, y - .048, .063), (.085, .146, .063), palette['leather'])


def hood(palette):
    """深い青緑の猫耳頭巾。暗い奥から丸い鼻とほほ笑みだけがのぞく。"""
    cloth('ShortCoat', [(.45, .247, .151, .013), (.48, .25, .151, .011),
          (.83, .180, .124, .007), (1.15, .22, .139, .008), (1.26, .17, .10, 0)],
          palette['teal'], .05)
    cloth('Capelet', [(1.00, .32, .18, 0), (1.028, .319, .177, 0),
          (1.19, .247, .158, .002), (1.30, .18, .127, .005),
          (1.34, .106, .10, 0)], palette['sea'], .07)
    oval('Hood', (0, .012, 1.48), (.165, .148, .175), palette['sea'])
    oval('HoodOpening', (0, -.079, 1.48), (.128, .103, .128), palette['shadow'])
    oval('Cheeks', (0, -.124, 1.445), (.093, .072, .067), palette['skin'])
    oval('Nose', (0, -.185, 1.466), (.029, .032, .023), palette['skin'])
    oval('BrowFold', (0, -.101, 1.533), (.141, .099, .055), palette['sea'])
    stroke('Smile', [(-.045, -.185, 1.436), (0, -.196, 1.426), (.045, -.185, 1.436)], .0028, palette['lip'])
    for side in (-1, 1):
        ear('HoodEar', side, 1.602, 1.74, palette['sea'], palette['copper'])
        sleeve('Sleeve', (.215 * side, 0, 1.13), (.233 * side, -.05, .79), .071, palette['teal'])
        oval('Glove', (.232 * side, -.052, .746), (.048, .051, .069), palette['leather'])
    for z, y in [(1.15, -.157), (1.09, -.167)]:
        oval('Toggle', (0, y, z), (.039, .014, .009), palette['gold'])


def mask(palette):
    """象牙色の木彫りの猫面と、赤い前掛け。目は細い弧、頬には朱の筆跡を置く。"""
    cloth('WorkShirt', [(.69, .223, .132, 0), (.88, .173, .125, 0),
          (1.14, .21, .14, 0), (1.23, .236, .12, .008), (1.30, .12, .091, 0)], palette['oat'])
    cloth('Apron', [(.32, .226, .128, .012), (.35, .23, .131, .01),
          (.84, .177, .138, -.003), (.93, .184, .14, -.004)], palette['brick'], .055)
    oval('Bib', (0, -.108, 1.006), (.135, .049, .198), palette['brick'])
    for side in (-1, 1):
        stroke('ApronTie', [(side * .113, -.126, 1.07), (side * .146, -.111, 1.221),
               (side * .157, -.016, 1.27), (side * .137, .103, 1.213)], .012, palette['brick'])
        sleeve('Sleeve', (.208 * side, 0, 1.20), (.248 * side, -.025, .959), .072, palette['oat'])
        sleeve('LowerSleeve', (.251 * side, -.027, .975), (.169 * side, -.125, .872), .056, palette['oat'])
        oval('Mitten', (.151 * side, -.14, .855), (.047, .049, .058), palette['leather'])
    oval('Hair', (0, .019, 1.469), (.125, .106, .169), palette['ink'])
    oval('TopKnot', (0, .062, 1.614), (.072, .069, .054), palette['ink'])
    oval('CatMask', (0, -.072, 1.485), (.144, .084, .143), palette['ivory'])
    for side in (-1, 1):
        ear('CarvedEar', side, 1.563, 1.69, palette['ivory'], palette['brick'])
        stroke('CrescentEye', [(side * .031, -.152, 1.49), (side * .065, -.147, 1.504),
               (side * .104, -.129, 1.497)], .0055, palette['ink'])
        for z in (1.473, 1.452):
            stroke('CheekPaint', [(side * .082, -.143, z), (side * .106, -.13, z+.004),
                   (side * .123, -.114, z+.012)], .0038, palette['brick'])
        stroke('Muzzle', [(0, -.156, 1.459), (side * .018, -.153, 1.447),
               (side * .040, -.15, 1.457)], .0028, palette['leather'])
    oval('Nose', (0, -.156, 1.467), (.017, .01, .009), palette['brick'])


def peddler(palette):
    """旅人の広いつば、長いひだの外套、毛を量る分銅に似た真鍮の留め金。"""
    cloth('Overcoat', [(.16, .246, .151, .02), (.187, .255, .152, .018),
          (.64, .20, .136, .014), (.95, .177, .129, .006), (1.16, .228, .14, .01),
          (1.25, .225, .125, 0), (1.31, .112, .086, 0)], palette['aubergine'], .08)
    for side in (-1, 1):
        sleeve('OvercoatSleeve', (.205 * side, 0, 1.21), (.237 * side, -.012, .79), .075, palette['aubergine'])
        oval('Glove', (.237 * side, -.014, .741), (.05, .053, .066), palette['leather'])
    cloth('ShoulderCape', [(1.075, .291, .173, .011), (1.10, .286, .17, .01),
          (1.24, .227, .152, .008), (1.32, .128, .106, 0)], palette['copper'], .035)
    oval('Face', (0, -.003, 1.466), (.102, .099, .151), palette['skin'])
    oval('Nose', (0, -.085, 1.488), (.028, .047, .032), palette['skin'])
    for side in (-1, 1):
        stroke('Moustache', [(0, -.105, 1.449), (.026 * side, -.105, 1.447),
               (.064 * side, -.092, 1.454)], .008, palette['oat'])
    cloth('Scarf', [(1.267, .14, .119, -.005), (1.294, .155, .126, -.006),
          (1.344, .123, .114, 0), (1.37, .107, .101, .001)], palette['teal'])
    oval('Fastener', (0, -.156, 1.19), (.022, .013, .026), palette['gold'])
    brim = cloth('BroadHat', [(1.519, .329, .273, -.01), (1.529, .334, .276, -.01),
          (1.55, .25, .210, -.004), (1.575, .147, .137, .001),
          (1.646, .119, .112, .011), (1.711, .069, .077, .032),
          (1.746, .027, .039, .061), (1.751, .01, .014, .081)], palette['ink'])
    # 前の縁が波打って目の上にかかり、後方は荷物に当たらないよう反る。
    for vertex in brim.data.vertices:
        vertex.co.z += min(1, (vertex.co.x ** 2 + vertex.co.y ** 2) / .085) * (.13 * vertex.co.y + .045 * vertex.co.x)
    brim.data.update()
    cloth('HatRibbon', [(1.573, .148, .139, 0), (1.586, .144, .137, 0),
          (1.605, .137, .13, .004)], palette['copper'])


# build に渡せる候補の種類と、その姿を造形する関数。ここに無い種類は convert_models.py の main が書き出す前に止める
COSTUMES = {'buyer_cat_hood': hood, 'buyer_cat_mask': mask, 'buyer_peddler': peddler}


def build(kind, flat_material):
    """指定した候補の立ち姿を空のシーンに生成する。"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    palette = {name: flat_material(name, (*rgb, 1)) for name, rgb in COLORS.items()}
    footwear(palette)
    COSTUMES[kind](palette)
