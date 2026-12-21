#!/usr/bin/env python3
"""Generate exact-dimension Google Play & Microsoft Store / MSIX visual assets
from the canonical two-tone branding pack (#F2E8D8 Pale Cream & #2B1D14 Dark Espresso).
"""

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DARK_ESPRESSO = (43, 29, 20)
PALE_CREAM = (242, 232, 216)

ICON_DARK = ROOT / "branding/icons/queen-of-the-nile-icon-dark-512x512.png"
BANNER_LEFT = ROOT / "branding/banners/queen-of-the-nile-by-quorfee/queen-of-the-nile-by-quorfee-banner-icon-left.png"
CINZEL_FONT = ROOT / "assets/fonts/Cinzel-Variable.ttf"

GP_DIR = ROOT / "packaging/google-play"
MSIX_ASSETS_DIR = ROOT / "packaging/msix/Assets"


def paste_centered(canvas: Image.Image, overlay: Image.Image, target_w: int, target_h: int, y_offset: int = 0) -> None:
    resized = overlay.resize((target_w, target_h), Image.Resampling.LANCZOS)
    x = (canvas.width - target_w) // 2
    y = (canvas.height - target_h) // 2 + y_offset
    if resized.mode == "RGBA":
        canvas.paste(resized, (x, y), resized)
    else:
        canvas.paste(resized, (x, y))


def build_google_play_assets(icon: Image.Image, banner: Image.Image) -> None:
    GP_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Google Play Feature Graphic: 1024x500 RGB (opaque, strict two-tone)
    fg = Image.new("RGB", (1024, 500), DARK_ESPRESSO)
    paste_centered(fg, banner, 960, 300, y_offset=-28)

    draw = ImageDraw.Draw(fg)
    # Subtle outer double-hairline Pale Cream cartouche frame
    draw.rectangle([(18, 18), (1005, 481)], outline=PALE_CREAM, width=2)
    draw.rectangle([(26, 26), (997, 473)], outline=PALE_CREAM, width=1)

    tagline = "42 NOMES  ·  12 PATRON DEITIES  ·  OFFLINE HEX STRATEGY"
    font = ImageFont.truetype(str(CINZEL_FONT), 20) if CINZEL_FONT.exists() else ImageFont.load_default()
    bbox = draw.textbbox((0, 0), tagline, font=font)
    tw = bbox[2] - bbox[0]
    tx = (fg.width - tw) // 2
    ty = 396
    draw.line([(tx - 40, ty - 16), (tx + tw + 40, ty - 16)], fill=PALE_CREAM, width=1)
    draw.text((tx, ty), tagline, fill=PALE_CREAM, font=font)
    fg.save(GP_DIR / "feature-graphic-1024x500.png", format="PNG", optimize=True)

    # 2. Google Play Hi-Res App Icon: 512x512 RGB (full-bleed square for Play mask)
    gp_icon = Image.new("RGB", (512, 512), DARK_ESPRESSO)
    paste_centered(gp_icon, icon, 444, 444)
    gp_icon.save(GP_DIR / "app-icon-512x512.png", format="PNG", optimize=True)


def build_msix_assets(icon: Image.Image, banner: Image.Image) -> None:
    MSIX_ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    # Transparent emblem tiles for taskbar / Start list
    for name, size in [("StoreLogo.png", 50), ("Square44x44Logo.png", 44)]:
        tile = icon.resize((size, size), Image.Resampling.LANCZOS)
        tile.save(MSIX_ASSETS_DIR / name, format="PNG", optimize=True)

    # Square tiles on Dark Espresso ground
    for name, size, pad_ratio in [
        ("Square150x150Logo.png", 150, 0.78),
        ("Square300x300Logo.png", 300, 0.84),
    ]:
        canvas = Image.new("RGB", (size, size), DARK_ESPRESSO)
        inner = int(round(size * pad_ratio))
        paste_centered(canvas, icon, inner, inner)
        canvas.save(MSIX_ASSETS_DIR / name, format="PNG", optimize=True)

    # Wide tile (310x150) & Splash screen (620x300)
    for name, width, height in [
        ("Wide310x150Logo.png", 310, 150),
        ("SplashScreen.png", 620, 300),
    ]:
        canvas = Image.new("RGB", (width, height), DARK_ESPRESSO)
        bw = int(round(width * 0.94))
        bh = int(round(bw * (banner.height / banner.width)))
        paste_centered(canvas, banner, bw, bh)
        canvas.save(MSIX_ASSETS_DIR / name, format="PNG", optimize=True)


def main() -> None:
    icon = Image.open(ICON_DARK).convert("RGBA")
    banner = Image.open(BANNER_LEFT).convert("RGBA")
    build_google_play_assets(icon, banner)
    build_msix_assets(icon, banner)
    print("Generated Google Play & MSIX store assets cleanly.")


if __name__ == "__main__":
    main()
