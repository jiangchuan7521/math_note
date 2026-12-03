"""将品牌图导出为 Android / iOS 启动图标（开发期工具）。

用法：先运行 tool/generate_app_icon.py，再运行本脚本。
"""
import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BRAND = os.path.join(ROOT, "assets", "branding")
ANDROID_RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
IOS_ICONS = os.path.join(ROOT, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset")

LEGACY = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
ADAPTIVE = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}

# 文件名 -> 像素边长
IOS_SIZES = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""

COLORS_XML = """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#2C4F72</color>
</resources>
"""


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if isinstance(img, str):
        with open(path, "w", encoding="utf-8") as f:
            f.write(img)
        return
    img.save(path, optimize=True)


def main():
    square = Image.open(os.path.join(BRAND, "app_icon_square.png")).convert("RGB")
    adaptive = Image.open(os.path.join(BRAND, "app_icon_adaptive.png")).convert("RGBA")

    for density, size in LEGACY.items():
        save(
            square.resize((size, size), Image.LANCZOS),
            os.path.join(ANDROID_RES, f"mipmap-{density}", "ic_launcher.png"),
        )
    for density, size in ADAPTIVE.items():
        save(
            adaptive.resize((size, size), Image.LANCZOS),
            os.path.join(ANDROID_RES, f"mipmap-{density}", "ic_launcher_foreground.png"),
        )

    save(ADAPTIVE_XML, os.path.join(ANDROID_RES, "mipmap-anydpi-v26", "ic_launcher.xml"))
    save(COLORS_XML, os.path.join(ANDROID_RES, "values", "colors.xml"))

    for name, px in IOS_SIZES.items():
        save(
            square.resize((px, px), Image.LANCZOS),
            os.path.join(IOS_ICONS, name),
        )

    save(square.resize((1024, 1024), Image.LANCZOS), os.path.join(BRAND, "store_icon_1024.png"))
    print("launcher icons applied")


if __name__ == "__main__":
    main()
