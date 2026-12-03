"""生成内置演示错题图片（题目原图 / 错题现场）。

仅用于开发期造数据：python3 tool/generate_demo_assets.py
依赖：Pillow + 系统 Noto CJK 字体 + 马善政毛笔字体（tool/fonts 或 /tmp/fonts）。
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "demo")
SANS = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
SERIF_BOLD = "/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc"
HAND_CANDIDATES = [
    os.path.join(ROOT, "tool", "fonts", "wenkai.ttf"),
    "/tmp/fonts/wenkai.ttf",
    "/tmp/fonts/hand.ttf",
]

PRINT = lambda size: ImageFont.truetype(SERIF_BOLD, size, index=2)
META = lambda size: ImageFont.truetype(SANS, size, index=2)
HAND = lambda size: ImageFont.truetype(
    next(p for p in HAND_CANDIDATES if os.path.exists(p)), size
)

INK = (33, 41, 56)
BLUE = (34, 62, 120)
RED = (176, 58, 46)
PAPER = (252, 249, 241)
LINE = (208, 224, 233)
MARGIN = (226, 150, 150)


def noise_paper(size, base=PAPER, amount=900):
    w, h = size
    img = Image.new("RGB", size, base)
    draw = ImageDraw.Draw(img)
    random.seed(7)
    for _ in range(amount):
        x, y = random.randrange(w), random.randrange(h)
        v = random.randint(-6, 6)
        draw.point((x, y), fill=tuple(max(0, min(255, c + v)) for c in base))
    return img


def wrap(draw, text, font, max_width):
    lines = []
    for para in text.split("\n"):
        cur = ""
        for ch in para:
            if draw.textlength(cur + ch, font=font) <= max_width:
                cur += ch
            else:
                lines.append(cur)
                cur = ch
        lines.append(cur)
    return lines


def compose_photo(paper, angle=-1.1, desk=(96, 88, 78)):
    """把纸张放到桌面并轻微旋转，模拟手机拍摄。"""
    w, h = paper.size
    canvas_w, canvas_h = w + 160, h + 160
    canvas = Image.new("RGB", (canvas_w, canvas_h), desk)
    # 桌面渐变
    grad = ImageDraw.Draw(canvas)
    for y in range(canvas_h):
        t = y / canvas_h
        grad.line([(0, y), (canvas_w, y)], fill=(
            int(desk[0] + 18 * t), int(desk[1] + 16 * t), int(desk[2] + 14 * t)))
    shadow = Image.new("RGBA", (w + 60, h + 60), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rectangle([30, 30, w + 30, h + 30], fill=(0, 0, 0, 110))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    canvas.paste(shadow, (60, 68), shadow)
    rotated = paper.rotate(angle, expand=True, resample=Image.BICUBIC)
    canvas.paste(rotated, ((canvas_w - rotated.width) // 2, (canvas_h - rotated.height) // 2))
    # 边角压暗
    vignette = Image.new("L", (canvas_w, canvas_h), 0)
    vd = ImageDraw.Draw(vignette)
    vd.ellipse([-canvas_w * 0.25, -canvas_h * 0.25, canvas_w * 1.25, canvas_h * 1.25], fill=255)
    vignette = vignette.filter(ImageFilter.GaussianBlur(120))
    black = Image.new("RGB", (canvas_w, canvas_h), (0, 0, 0))
    return Image.composite(canvas, black, vignette)


def problem_sheet(title, question, sub="", footer="姓名：____________    班级：____________"):
    w, h = 880, 620
    img = noise_paper((w, h))
    d = ImageDraw.Draw(img)
    d.text((56, 40), title, font=META(21), fill=(110, 116, 128))
    d.line([(56, 78), (w - 56, 78)], fill=(214, 214, 208), width=2)
    y = 118
    for line in wrap(d, question, PRINT(36), w - 120):
        d.text((60, y), line, font=PRINT(36), fill=INK)
        y += 58
    if sub:
        y += 10
        for line in wrap(d, sub, META(23), w - 120):
            d.text((64, y), line, font=META(23), fill=(96, 103, 116))
            y += 40
    d.text((56, h - 62), footer, font=META(19), fill=(140, 146, 156))
    d.text((w - 92, h - 62), "第 1 页", font=META(18), fill=(160, 166, 174))
    return img


def ruled_page():
    w, h = 880, 1120
    img = noise_paper((w, h), base=(253, 251, 245), amount=1400)
    d = ImageDraw.Draw(img)
    y = 176
    while y < h - 40:
        d.line([(92, y), (w - 56, y)], fill=LINE, width=2)
        y += 54
    d.line([(92, 90), (92, h - 40)], fill=MARGIN, width=2)
    d.text((110, 44), "错题现场 · 原始解题过程", font=META(21), fill=(150, 150, 150))
    return img


def write_hand(img, lines, start=(140, 190), font=None, color=BLUE, jitter=True, line_h=58, rotate=0.0):
    """逐行写手写体，行间轻微旋转，模拟真实笔迹。"""
    font = font or HAND(46)
    canvas = img.convert("RGBA")
    for i, line in enumerate(lines):
        tmp = Image.new("RGBA", (1100, 110), (255, 255, 255, 0))
        td = ImageDraw.Draw(tmp)
        td.text((6, 6), line, font=font, fill=color)
        if jitter:
            tmp = tmp.rotate(random.uniform(-0.9, 0.9), resample=Image.BICUBIC)
        canvas.alpha_composite(tmp, (start[0], start[1] + i * line_h))
    return canvas.convert("RGB")


def stamp(img, text, xy, size=120, color=RED, angle=-8):
    layer = Image.new("RGBA", (420, 240), (255, 255, 255, 0))
    d = ImageDraw.Draw(layer)
    d.text((10, 10), text, font=HAND(size), fill=color)
    layer = layer.rotate(angle, expand=True, resample=Image.BICUBIC)
    img.paste(layer, xy, layer)


def save(img, name):
    img.save(os.path.join(OUT, name), "PNG", optimize=True)
    print("wrote", name, img.size)


def main():
    random.seed(3)
    os.makedirs(OUT, exist_ok=True)

    # 1. 一元二次方程
    p = problem_sheet(
        "八年级数学 · 随堂练习（第 3 题）",
        "3. 解方程：x² − 5x + 6 = 0",
        "要求：写出完整的解题过程。",
    )
    save(compose_photo(p, angle=-1.4), "q1_problem.png")

    w1 = ruled_page()
    w1 = write_hand(w1, [
        "解：x² − 5x + 6 = 0",
        "(x − 1)(x − 6) = 0",
        "∴ x₁ = 1，x₂ = 6",
    ], font=HAND(48))
    stamp(w1, "✗", (620, 620), size=150)
    stamp(w1, "拆项只看积？\n和也要核对！", (410, 760), size=54, angle=-4)
    save(compose_photo(w1, angle=1.6), "q1_working.png")

    # 2. 分式方程
    p = problem_sheet(
        "八年级数学 · 分式方程专项（第 5 题）",
        "5. 解分式方程：\n1/(x − 2) + 3 = (x − 1)/(x − 2)",
        "注意：解完要检验。",
    )
    save(compose_photo(p, angle=1.2), "q2_problem.png")

    w2 = ruled_page()
    w2 = write_hand(w2, [
        "去分母：1 + 3(x − 2) = x − 1",
        "1 + 3x − 6 = x − 1",
        "2x = 4",
        "x = 2",
    ], font=HAND(47), start=(130, 200))
    # 红圈强调
    d = ImageDraw.Draw(w2)
    d.ellipse([520, 470, 700, 545], outline=RED, width=4)
    stamp(w2, "增根！没检验", (440, 760), size=62, angle=-5)
    save(compose_photo(w2, angle=-1.8), "q2_working.png")

    # 3. 直角三角形（含手绘示意图）
    p = problem_sheet(
        "八年级数学 · 勾股定理（第 7 题）",
        "7. 直角三角形的两条边长分别为 3 和 4，求第三条边长。",
        "提示：题目没有说明哪条边是斜边。",
    )
    d = ImageDraw.Draw(p)
    # 简笔直角三角形
    d.line([(560, 470), (780, 470)], fill=INK, width=3)
    d.line([(560, 470), (560, 330)], fill=INK, width=3)
    d.line([(560, 330), (780, 470)], fill=INK, width=3)
    d.rectangle([560, 452, 578, 470], outline=INK, width=2)
    d.text((640, 480), "4", font=META(22), fill=INK)
    d.text((520, 380), "3", font=META(22), fill=INK)
    d.text((680, 372), "?", font=META(22), fill=INK)
    save(compose_photo(p, angle=-0.8), "q3_problem.png")

    w3 = ruled_page()
    w3 = write_hand(w3, [
        "由勾股定理：",
        "c = √(3² + 4²)",
        "  = √25 = 5",
        "答：第三条边长为 5。",
    ], font=HAND(48), start=(130, 200))
    stamp(w3, "还有另一种情况？", (360, 780), size=60, angle=-4)
    save(compose_photo(w3, angle=1.3), "q3_working.png")


if __name__ == "__main__":
    main()
