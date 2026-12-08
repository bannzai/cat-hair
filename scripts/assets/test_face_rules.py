"""face_rules.py の髪の生え際と鼻を足すかの判定のテスト (issue #152)。Blender を使わずに
`python3 -m unittest scripts/assets/test_face_rules.py` で動く (.github/workflows/convert-models.yml が実行する)。
"""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import face_rules  # noqa: E402

# 判定に使う目の中心の高さ。生え際の境は目の高さからの差で決まるため、0 でない値で差の向きを確かめる
EYE_Z = 1.5
# 境の値から少しだけずらす幅 (blend の単位)。生え際の定数の桁 (0.01) より十分小さい
NUDGE = 0.001


class IsHairTest(unittest.TestCase):
    """is_hair の 3 つの条件 (額・こめかみ・耳より後ろ) を、1 つだけが当たる面と、どれも当たらない面で確かめる"""

    def test_forehead_only(self) -> None:
        """額の生え際より上の顔の前の面は、奥行が浅くても髪"""
        self.assertTrue(face_rules.is_hair(EYE_Z + face_rules.HAIRLINE_FRONT_RISE + NUDGE, 0.0, EYE_Z))

    def test_forehead_boundary_is_not_hair(self) -> None:
        """額の生え際の高さちょうどの顔の前の面は髪にしない (境を含まない)"""
        self.assertFalse(face_rules.is_hair(EYE_Z + face_rules.HAIRLINE_FRONT_RISE, 0.0, EYE_Z))

    def test_temple_only(self) -> None:
        """こめかみより後ろで目の少し上より上、額の生え際より下、耳より前の面は髪"""
        depth = face_rules.HAIRLINE_TEMPLE_DEPTH + NUDGE
        self.assertLess(depth, face_rules.HAIRLINE_BACK_DEPTH)
        self.assertTrue(face_rules.is_hair(EYE_Z + face_rules.HAIRLINE_TEMPLE_RISE + NUDGE, depth, EYE_Z))

    def test_temple_depth_needs_height(self) -> None:
        """こめかみより後ろでも、目の少し上より下で耳より前の面は髪にしない"""
        depth = face_rules.HAIRLINE_TEMPLE_DEPTH + NUDGE
        self.assertFalse(face_rules.is_hair(EYE_Z + face_rules.HAIRLINE_TEMPLE_RISE - NUDGE, depth, EYE_Z))

    def test_temple_height_needs_depth(self) -> None:
        """目の少し上より上でも、こめかみより前で額の生え際より下の面は髪にしない"""
        depth = face_rules.HAIRLINE_TEMPLE_DEPTH - NUDGE
        self.assertFalse(face_rules.is_hair(EYE_Z + face_rules.HAIRLINE_TEMPLE_RISE + NUDGE, depth, EYE_Z))

    def test_back_only(self) -> None:
        """耳より後ろで首の付け根より上、目の少し上より下の面は髪"""
        depth = face_rules.HAIRLINE_BACK_DEPTH + NUDGE
        self.assertTrue(face_rules.is_hair(EYE_Z - face_rules.HAIRLINE_BACK_DROP + NUDGE, depth, EYE_Z))

    def test_back_below_neck_is_not_hair(self) -> None:
        """耳より後ろでも首の付け根より下の面は髪にしない"""
        depth = face_rules.HAIRLINE_BACK_DEPTH + NUDGE
        self.assertFalse(face_rules.is_hair(EYE_Z - face_rules.HAIRLINE_BACK_DROP - NUDGE, depth, EYE_Z))

    def test_face_is_not_hair(self) -> None:
        """目の高さの顔の前の面は髪にしない"""
        self.assertFalse(face_rules.is_hair(EYE_Z, 0.0, EYE_Z))


class NeedsNoseTest(unittest.TestCase):
    """needs_nose の下限 NOSE_MIN_PROTRUSION の前後を確かめる"""

    def test_flat_face_needs_nose(self) -> None:
        """出っ張りが下限より小さい顔には鼻を足す"""
        self.assertTrue(face_rules.needs_nose(face_rules.NOSE_MIN_PROTRUSION - NUDGE))

    def test_boundary_does_not_need_nose(self) -> None:
        """出っ張りが下限ちょうどの顔には鼻を足さない (境を含まない)"""
        self.assertFalse(face_rules.needs_nose(face_rules.NOSE_MIN_PROTRUSION))

    def test_protruding_face_does_not_need_nose(self) -> None:
        """出っ張りが下限より大きい顔には鼻を足さない"""
        self.assertFalse(face_rules.needs_nose(face_rules.NOSE_MIN_PROTRUSION + NUDGE))


if __name__ == "__main__":
    unittest.main()
