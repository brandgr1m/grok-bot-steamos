#!/usr/bin/env python3
"""Regenerate assets/library. Install does not run this; it copies the PNGs."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "assets" / "brand.png"
OUT = ROOT / "assets" / "library"
FONT = Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
BG = (16, 18, 24, 255)
FG = (242, 242, 246, 255)
MUTED = (168, 172, 184, 255)


def mark(size: int) -> Image.Image:
    src = Image.open(BRAND).convert("RGBA")
    painted = Image.new("RGBA", src.size, (*FG[:3], 0))
    painted.putalpha(src.getchannel("A"))
    return painted.resize((size, size), Image.Resampling.LANCZOS)


def background(width: int, height: int, transparent: bool = False) -> Image.Image:
    color = (0, 0, 0, 0) if transparent else BG
    image = Image.new("RGBA", (width, height), color)
    if transparent:
        return image
    glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(glow)
    radius = int(min(width, height) * 0.42)
    cx, cy = width // 2, int(height * 0.42)
    draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=(70, 92, 140, 90))
    glow = glow.filter(ImageFilter.GaussianBlur(radius // 3 or 1))
    return Image.alpha_composite(image, glow)


def label(image: Image.Image, text: str, size: int, y: int, fill=FG) -> None:
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype(str(FONT), size)
    box = draw.textbbox((0, 0), text, font=font)
    x = (image.width - (box[2] - box[0])) // 2 - box[0]
    draw.text((x, y), text, font=font, fill=fill)


def compose(width: int, height: int, mark_size: int, text: str, text_size: int, transparent: bool = False) -> Image.Image:
    image = background(width, height, transparent)
    icon = mark(mark_size)
    y = (height - mark_size) // 2 - (text_size if text else 0)
    image.alpha_composite(icon, ((width - mark_size) // 2, max(24, y)))
    if text:
        label(image, text, text_size, height - text_size - int(height * 0.08))
    return image


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    compose(600, 900, 280, "Grok Bot", 54).save(OUT / "grid.png")
    compose(920, 430, 220, "Grok Bot", 48).save(OUT / "wide.png")
    compose(1920, 620, 280, "Grok Bot", 64).save(OUT / "hero.png")
    compose(640, 360, 180, "Grok Bot", 42, transparent=True).save(OUT / "logo.png")
    icon = background(256, 256)
    glyph = mark(168)
    icon.alpha_composite(glyph, ((256 - 168) // 2, (256 - 168) // 2))
    icon.save(OUT / "icon.png")
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
