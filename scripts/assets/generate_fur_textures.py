"""毛の見た目の候補 (scripts/hair_look.gd) が使う画像を、乱数の種を固定して描き直すスクリプト。
床に積もった毛の山の絵 3 枚 (端をまたぐ毛は反対側にも描き、並べてもつなぎ目が出ない) と、
ふわっとした毛束の 1 本に貼る、透明な地に細い毛を扇形に並べた絵 1 枚を assets/textures/ に書き出す (issue #121)。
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
# 床の山の絵の 1 辺 (px)。今の floor_fur.png と同じ 512 にし、山の UV の繰り返し (floor_fur.gd の 1.5 倍) で見える細かさをそろえる
SIZE = 512
# 縦横 4 倍で描いてから縮め、1 px 未満の細い毛の縁をなめらかにする
SUPERSAMPLE = 4
# 毛の色と、その色の毛を選ぶ重み。今の floor_fur.png の白・黒・茶の 3 系統 (平均の色 103, 85, 73) に近い配分にした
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


def draw_strand(draw: ImageDraw.ImageDraw, points: list, base_width: float, color: tuple, wrap: int) -> None:
    """points (縮める前の座標) を通る、根元 base_width から先端へ細くなる毛を描く。
    wrap が 0 でなければ、上下左右と斜めに wrap ずらした位置にも描き、絵を並べた時に端の毛がつながるようにする。"""
    last = len(points) - 1
    for ox, oy in [(dx * wrap, dy * wrap) for dx in (-1, 0, 1) for dy in (-1, 0, 1)] if wrap else [(0, 0)]:
        for i in range(last):
            width = max(1, round(base_width * (1.0 - 0.85 * i / last)))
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
    """ふわっとした毛束の 1 本 (hair_look.gd の LOOK_WISP) に貼る絵。下端の中央 (根元) から上端へ細い毛を扇形に広げ、
    毛の無い所は透明にする。色は白で描き、毛の色は MultiMesh の 1 本ごとの色を掛けて付ける。"""
    rng = random.Random(121004)
    width, height = 128, 512
    big_w, big_h = width * SUPERSAMPLE, height * SUPERSAMPLE
    image = Image.new("RGBA", (big_w, big_h), (255, 255, 255, 0))
    draw = ImageDraw.Draw(image)
    # 14 本は、1 本の毛束を 1 m 先から見た時に数本の毛に見分けられ、隙間が透けて塊に見えない本数の見当
    for _ in range(14):
        root_x = big_w * rng.uniform(0.42, 0.58)
        tip_x = big_w * rng.uniform(0.08, 0.92)
        sway = big_w * rng.uniform(-0.12, 0.12)
        points = []
        for i in range(33):
            t = i / 32
            x = root_x + (tip_x - root_x) * t + sway * math.sin(math.pi * t)
            points.append((x, big_h * (1.0 - t)))
        shade = int(255 * rng.uniform(0.78, 1.0))
        # 根元の太さ 2.5〜4 px (縮めた後)。幅 128 px の絵を 1 本の板 (幅 8 mm) に貼った時、1 本の毛が
        # 0.16〜0.25 mm になり、床の山の絵の細い毛と同じ程度の細さに見える
        draw_strand(draw, points, rng.uniform(5.0, 8.0) * SUPERSAMPLE / 2, (shade, shade, shade, 255), 0)
    return image.resize((width, height), Image.LANCZOS)


def main() -> None:
    """4 枚の絵を書き出す。種を固定しているので、何度実行しても同じ画素になる。"""
    for name, image in {
        # 細くしなやかな毛: 長くなめらかに曲がる細い毛 (根元 1.1〜1.8 px)
        "floor_fur_soft.png": floor_texture(12101, 4400, (70, 150), (1.1, 1.8), 1.6, (0, 0), (1, 1), 0.0),
        # くるんと曲がった毛: 縮れの波を持つ短めの毛を密に重ねる
        "floor_fur_curl.png": floor_texture(12102, 3400, (50, 110), (1.1, 1.7), 2.0, (1.2, 2.2), (16, 26), 0.0),
        # ふわっとした毛束: ごく細い毛をさらに密に重ね、ぼかした層で空気を含んだ柔らかさを出す
        "floor_fur_wisp.png": floor_texture(12103, 6000, (30, 80), (0.7, 1.1), 2.0, (0, 0), (1, 1), 1.2),
        "hair_wisp_card.png": wisp_card(),
    }.items():
        image.save(os.path.join(OUT_DIR, name), optimize=True)
        pixels = np.asarray(image).astype(float)
        print(f"{name}: {image.size} {image.mode} 平均 {pixels.reshape(-1, pixels.shape[-1]).mean(0).round(1)}")


if __name__ == "__main__":
    main()
