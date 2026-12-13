"""買取業者の顔の加工 (convert_models.py の add_face_features と paint_hair) が、測った値から部位を足すか・面を髪にするかを
決める判定。Blender (bpy) を使わないため、scripts/assets/test_face_rules.py が Blender の外で確かめる (issue #152)。
"""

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


def is_hair(center_z: float, depth: float, eye_z: float) -> bool:
    """面の中心の高さ center_z・顔の前の面からの奥行 depth の面を、目の中心の高さ eye_z の頭で髪にするか。
    額の生え際より上、こめかみより後ろで目の少し上より上、耳より後ろで首の付け根より上のどれかに当たれば髪"""
    return (center_z > eye_z + HAIRLINE_FRONT_RISE
            or (depth > HAIRLINE_TEMPLE_DEPTH and center_z > eye_z + HAIRLINE_TEMPLE_RISE)
            or (depth > HAIRLINE_BACK_DEPTH and center_z > eye_z - HAIRLINE_BACK_DROP))


def needs_nose(protrusion: float) -> bool:
    """目の高さの顔の面からの鼻先の出っ張り protrusion が、鼻の形を足すほど小さいか"""
    return protrusion < NOSE_MIN_PROTRUSION
