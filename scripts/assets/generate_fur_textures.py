"""猫の毛の見た目 (scripts/hair_look.gd) が使う画像を、乱数の種を固定して描き直すスクリプト。
床に積もった毛の山の絵 1 枚 (端をまたぐ毛は反対側にも描き、並べてもつなぎ目が出ない) と、
毛束の 1 本に貼る、透明な地に弓なりの細い毛を束ねた絵 1 枚を assets/textures/ に書き出す (issue #121・#201)。
ゲームはこのスクリプトを実行しない。描き直した時は、Godot が作る .import を CI の artifact cat-hair-generated から取り出す。

使い方: python3 scripts/assets/generate_fur_textures.py (Pillow と NumPy が要る)
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# 書き出す先 (リポジトリの直下から見たパス)
OUT_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")
# 床の山の絵の 1 辺 (px)。前に使っていた床の山の絵と同じ 512 にし、山の UV の繰り返し (floor_fur.gd の 1.5 倍) で見える細かさをそろえる
SIZE = 512
# 縦横 4 倍で描いてから縮め、1 px 未満の細い毛の縁をなめらかにする
SUPERSAMPLE = 4
# 毛の色と、その色の毛を選ぶ重み。前に使っていた床の山の絵の白・黒・茶の 3 系統 (平均の色 103, 85, 73) に近い配分にした
PALETTE = [
    ((222, 214, 200), 0.30),
    ((236, 230, 220), 0.08),
    ((44, 36, 32), 0.22),
    ((72, 58, 50), 0.12),
    ((168, 92, 44), 0.18),
    ((132, 80, 48), 0.10),
]
# 毛の隙間に見える下の層の色 (重なった毛の影)。今の絵の暗い所に近い焦げ茶
UNDERCOAT = (52, 42, 36)


def pick_color(rng: random.Random) -> tuple:
    """PALETTE の重みで毛の色を 1 つ選び、毛ごとの明るさの差 (±12%) を付けて返す。"""
    roll = rng.random() * sum(weight for _, weight in PALETTE)
    for color, weight in PALETTE:
        roll -= weight
        if roll <= 0:
            break
    shade = rng.uniform(0.88, 1.12)
    return tuple(min(255, int(channel * shade)) for channel in color)


def draw_strand(
    draw: ImageDraw.ImageDraw, points: list, base_width: float, color: tuple, wrap: int, root_taper: float = 0.0
) -> None:
    """points (縮める前の座標) を通る、根元 base_width から先端へ細くなる毛を描く。
    wrap が 0 でなければ、上下左右と斜めに wrap ずらした位置にも描き、絵を並べた時に端の毛がつながるようにする。
    root_taper が 0 でなければ、根元から毛の長さのその割合までは太さを 3 割から増やし、根元も細く見せる。"""
    last = len(points) - 1
    for ox, oy in [(dx * wrap, dy * wrap) for dx in (-1, 0, 1) for dy in (-1, 0, 1)] if wrap else [(0, 0)]:
        for i in range(last):
            width = base_width * (1.0 - 0.85 * i / last)
            if root_taper > 0.0:
                width *= min(1.0, 0.3 + 0.7 * i / (last * root_taper))
            width = max(1, round(width))
            b = (points[i + 1][0] + ox, points[i + 1][1] + oy)
            draw.line([(points[i][0] + ox, points[i][1] + oy), b], fill=color, width=width)
            # 線の継ぎ目に丸を置き、太い所で折れ目に隙間が出ないようにする
            r = width / 2
            draw.ellipse([b[0] - r, b[1] - r, b[0] + r, b[1] + r], fill=color)


def curve(rng: random.Random, length: float, bend: float, wave_amp: float, wave_len: float, steps: int) -> list:
    """長さ length (px) の毛の中心線の点を返す。bend は全体の曲がり (rad)、wave_amp・wave_len は細かい縮れの振幅と波長 (px)。"""
    x, y = rng.uniform(0, SIZE * SUPERSAMPLE), rng.uniform(0, SIZE * SUPERSAMPLE)
    angle = rng.uniform(0, math.tau)
    step = length / steps
    phase = rng.uniform(0, math.tau)
    points = []
    for i in range(steps + 1):
        t = i * step
        side = wave_amp * math.sin(phase + math.tau * t / wave_len) if wave_amp else 0.0
        points.append((x - math.sin(angle) * side, y + math.cos(angle) * side))
        angle += bend / steps
        x += math.cos(angle) * step
        y += math.sin(angle) * step
    return points


def floor_texture(
    seed: int, count: int, length: tuple, width: tuple, bend: float, wave: tuple, wave_len: tuple, blur: float
) -> Image.Image:
    """床に積もった毛の山の絵を描く。count 本の毛を、長さ length・根元の太さ width・縮れの振幅 wave と波長 wave_len
    (どれも縮めた後の px の範囲) で重ねる。bend は 1 本の毛全体の曲がりの上限 (rad)、blur は柔らかさのぼかしの半径 (px)。"""
    rng = random.Random(seed)
    big = SIZE * SUPERSAMPLE
    image = Image.new("RGB", (big, big), UNDERCOAT)
    draw = ImageDraw.Draw(image)
    for _ in range(count):
        points = curve(
            rng,
            rng.uniform(*length) * SUPERSAMPLE,
            rng.uniform(-bend, bend),
            rng.uniform(*wave) * SUPERSAMPLE if wave[1] > 0 else 0.0,
            rng.uniform(*wave_len) * SUPERSAMPLE,
            # 1 本を 24 本の線分で描く。縮れた毛のほとんど (長さ 96 px 以下か波長が長いもの) で波 1 回に 4 本以上の線分が入り、
            # 波が角張らない数 (最も短い波長 16 px で長さ 110 px の毛でも 3.5 本)
            24,
        )
        draw_strand(draw, points, rng.uniform(*width) * SUPERSAMPLE, pick_color(rng), big)
    image = image.resize((SIZE, SIZE), Image.LANCZOS)
    if blur > 0:
        # ぼかした層を半分重ね、毛の輪郭を残したまま、細い毛が空気を含んで重なった柔らかさを出す
        image = Image.blend(image, image.filter(ImageFilter.GaussianBlur(blur)), 0.5)
    return image


def wisp_card() -> Image.Image:
    """毛束の 1 本 (hair_look.gd の build_mesh の板) に貼る絵。下端 (根元) から上端へ、同じ向きに弓なりに曲がる毛を束ね、
    毛先をばらけさせる。長さ・太さ・曲がりを毛ごとに変え、下に綿毛をぼかして敷いて、直線の交差に見せない (issue #201)。
    毛の無い所は透明にする。色は白で描き、毛の色は MultiMesh の 1 本ごとの色を掛けて付ける。"""
    rng = random.Random(201)
    width, height = 256, 512
    big_w, big_h = width * SUPERSAMPLE, height * SUPERSAMPLE

    def layer(count: int, lengths: tuple, widths: tuple, shades: tuple, spread: float) -> Image.Image:
        """count 本の毛を描いた透明な絵。lengths は板の長さに対する割合、widths は根元の太さ (縮めた後の px)、
        spread は毛先のばらける幅 (板の幅に対する割合)"""
        image = Image.new("RGBA", (big_w, big_h), (255, 255, 255, 0))
        draw = ImageDraw.Draw(image)
        for _ in range(count):
            length = rng.uniform(*lengths)
            start = rng.uniform(0.02, 0.30)
            root = rng.gauss(0.30, 0.06)
            bow = rng.uniform(0.34, 0.52)
            fan = rng.uniform(-spread, spread)
            curl = rng.uniform(-0.10, 0.10)
            phase = rng.uniform(0, math.tau)
            points = []
            for i in range(41):
                t = i / 40
                y = start + (0.97 - start) * length * t
                # 弓なりの曲がり (束で共通の向き) に、毛先へ行くほど大きいばらけと縮れを足す
                x = root + bow * math.sin(math.pi * 0.95 * y) + fan * t**1.8
                x += curl * t * math.sin(phase + math.tau * 0.9 * t)
                points.append((big_w * min(0.97, max(0.03, x)), big_h * (1.0 - y)))
            shade = int(255 * rng.uniform(*shades))
            # 根元側の 4 分の 1 で太さを増やす。0 では根元の切り口が太い棒に見え、0.6 では束の中ほどまで細くなる
            draw_strand(draw, points, rng.uniform(*widths) * SUPERSAMPLE, (shade, shade, shade, 255), 0, 0.25)
        return image

    # 下の値は見た目で選んだ見当。1 つずつ変えて描いた絵を並べ、書いた違いが出ることを確かめた (issue #215)。
    # 綿毛: 短い毛をぼかし、束の中ほどに薄い厚みを作る。無くすと線だけの束に見え、倍の 80 本では薄い所の広さが 15% しか
    # 増えないため 40 本で足りる。長さは板の 0.8 倍までにする (1.0 倍では毛先の間まで曇る)。太さ 3〜5 px は、1〜2 px では
    # ほとんど見えず、8〜10 px では上の毛が埋もれるため、その間にした。毛先のばらけ 0.20 は、0.6 では束の外へはみ出すため。
    # 明るさは上に重ねる毛よりわずかに暗くする (変えても見た目の差は小さい)
    under = layer(40, (0.35, 0.8), (3.0, 5.0), (0.80, 0.95), 0.20)
    # ぼかしは綿毛の太さの上限と同じ 5 px。1 px では綿毛の 1 本ずつが線に見え、12 px に広げてもほとんど変わらない
    under = under.resize((width, height), Image.LANCZOS).filter(ImageFilter.GaussianBlur(5))
    # 不透明度は半分弱。1.0 では束の中ほどが白い塊に見え、上に重ねた毛を見分けにくい
    under.putalpha(under.getchannel("A").point(lambda value: int(value * 0.45)))
    # 見分けられる毛: 細い毛を多めに、太い毛を数本重ねて太さの違いを出す。17 本と 5 本は、半分では束がまばらな線になり、
    # 倍では中ほどが詰まって塊に見えるため、その間にした。太さは、幅 256 px の絵を幅 16 mm の板 (hair_look.gd の
    # CARD_HALF_WIDTH_M の 2 倍) に貼ると、細い毛が 0.10〜0.16 mm、太い毛が 0.21〜0.30 mm になる値で、太い毛を無くすと
    # 強弱が消える。長さは、どちらも短くすると毛先まで続く弓なりの形が崩れるため、太い毛は板の長さいっぱいまで伸ばす。
    # 毛先のばらけは、0 では毛先が筆のようにそろい、倍では毛が離れて交差するため、その間にした。
    # 明るさは太い毛を明るくする (変えても見た目の差は小さい)
    card = np.asarray(Image.alpha_composite(under, Image.alpha_composite(
        layer(17, (0.5, 0.95), (1.6, 2.6), (0.82, 0.98), 0.26),
        layer(5, (0.8, 1.0), (3.4, 4.8), (0.92, 1.0), 0.18),
    ).resize((width, height), Image.LANCZOS))).copy()
    # 透明な画素の色を白にそろえ、縮小した絵の毛の縁に暗い色がにじまないようにする
    card[card[..., 3] == 0, :3] = 255
    return Image.fromarray(card, "RGBA")


def main() -> None:
    """2 枚の絵を書き出す。種を固定しているので、何度実行しても同じ画素になる。"""
    for name, image in {
        # ごく細い毛を密に重ね、ぼかした層で空気を含んだ柔らかさを出す
        "floor_fur_wisp.png": floor_texture(12103, 6000, (30, 80), (0.7, 1.1), 2.0, (0, 0), (1, 1), 1.2),
        "hair_wisp_card.png": wisp_card(),
    }.items():
        image.save(os.path.join(OUT_DIR, name), optimize=True)
        pixels = np.asarray(image).astype(float)
        print(f"{name}: {image.size} {image.mode} 平均 {pixels.reshape(-1, pixels.shape[-1]).mean(0).round(1)}")


if __name__ == "__main__":
    main()
