"""生成品牌图标（开发期工具）。"""
import math

from PIL import Image, ImageDraw

SIZE = 2048


def gradient_bg():
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    for y in range(SIZE):
        t = y / SIZE
        color = (
            int(44 - 16 * t),
            int(79 - 26 * t),
            int(114 - 44 * t),
            255,
        )
        draw.line([(0, y), (SIZE, y)], fill=color)
    return img


def rounded_bg():
    img = gradient_bg()
    mask = Image.new("L", (SIZE, SIZE), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, SIZE - 1, SIZE - 1], radius=int(SIZE * 0.22), fill=255
    )
    img.putalpha(mask)
    return img


def star(draw, cx, cy, radius, inner, fill):
    points = []
    for i in range(10):
        angle = -math.pi / 2 + i * math.pi / 5
        r = radius if i % 2 == 0 else inner
        points.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    draw.polygon(points, fill=fill)


def draw_mark(draw, scale=1.0, cx=SIZE / 2, cy=SIZE / 2):
    cream = (250, 245, 232, 255)
    width = int(900 * scale)
    height = int(560 * scale)
    left = cx - width // 2
    top = cy - height // 2 + int(40 * scale)
    draw.polygon(
        [
            (left, top + int(60 * scale)),
            (cx - 10, top + int(10 * scale)),
            (cx - 10, top + height - 40),
            (left, top + height),
        ],
        fill=cream,
    )
    draw.polygon(
        [
            (cx + 10, top + int(10 * scale)),
            (left + width, top + int(60 * scale)),
            (left + width, top + height),
            (cx + 10, top + height - 40),
        ],
        fill=(238, 232, 216, 255),
    )
    draw.line(
        [(cx, top + 8), (cx, top + height - 34)],
        fill=(210, 202, 184, 255),
        width=int(10 * scale),
    )
    for i in range(4):
        y = top + int((150 + i * 80) * scale)
        draw.line(
            [(left + int(90 * scale), y), (cx - int(90 * scale), y - int(6 * scale))],
            fill=(198, 193, 180, 255),
            width=int(6 * scale),
        )
        draw.line(
            [(cx + int(90 * scale), y - int(6 * scale)), (left + width - int(90 * scale), y)],
            fill=(198, 193, 180, 255),
            width=int(6 * scale),
        )
    draw.polygon(
        [
            (cx + int(220 * scale), top + int(10 * scale)),
            (cx + int(300 * scale), top + int(10 * scale)),
            (cx + int(300 * scale), top + int(170 * scale)),
            (cx + int(260 * scale), top + int(130 * scale)),
            (cx + int(220 * scale), top + int(170 * scale)),
        ],
        fill=(217, 99, 74, 255),
    )
    star(
        draw,
        cx + int(345 * scale),
        top - int(40 * scale),
        int(120 * scale),
        int(52 * scale),
        (232, 183, 74, 255),
    )
    star(
        draw,
        cx + int(345 * scale),
        top - int(40 * scale),
        int(78 * scale),
        int(34 * scale),
        (250, 214, 128, 255),
    )


def main():
    background = rounded_bg()
    draw_mark(ImageDraw.Draw(background))
    background.save("assets/branding/app_icon.png")

    # 满幅方形：供 iOS（系统自行裁圆角）与 Android 传统图标使用。
    square = gradient_bg()
    draw_mark(ImageDraw.Draw(square), scale=0.94)
    square.save("assets/branding/app_icon_square.png")

    foreground = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_mark(ImageDraw.Draw(foreground), scale=0.78)
    foreground.save("assets/branding/app_icon_foreground.png")

    # Android 自适应图标前景：内容收进 66% 安全区。
    adaptive = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw_mark(ImageDraw.Draw(adaptive), scale=1.24)
    adaptive.save("assets/branding/app_icon_adaptive.png")
    print("icons written")


if __name__ == "__main__":
    main()
