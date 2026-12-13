"""Genera los iconos de Audixa a partir de assets/branding/audixa_logo.png.

Uso:  python3 tool/generate_icons.py
Requiere Pillow (`pip install pillow`).

Produce:
  * android/app/src/main/res/mipmap-*/ic_launcher.png, ic_launcher_round.png,
    ic_launcher_foreground.png, ic_launcher_monochrome.png
  * android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml (+ round)
  * assets/branding/audixa_icon.png  (icono para la UI de Flutter)
"""
from pathlib import Path
import sys

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
LOGO = ROOT / 'assets/branding/audixa_logo.png'
RES = ROOT / 'android/app/src/main/res'

# Colores de la marca (tomados del logo).
BG_CENTER = (20, 15, 45)
BG_EDGE = (9, 7, 24)

DENSITIES = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
}
SIZES = (48, 72, 96, 144, 192, 512)


def radial_background(size: int) -> Image.Image:
    """Fondo cuadrado con degradado radial suave (replica el del logo)."""
    small = 128
    img = Image.new('RGB', (small, small))
    px = img.load()
    c = small / 2
    maxd = (2 ** 0.5) * c
    for y in range(small):
        for x in range(small):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5 / maxd
            d = min(d, 1.0)
            px[x, y] = tuple(
                round(BG_CENTER[i] + (BG_EDGE[i] - BG_CENTER[i]) * d) for i in range(3)
            )
    return img.resize((size, size), Image.LANCZOS)


def color_square() -> Image.Image:
    """Fondo tipo icono: cuadrado redondeado con el logo dentro (para Android 7-)."""
    size = 1024
    bg = radial_background(size).convert('RGBA')
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=int(size * 0.22), fill=255
    )
    bg.putalpha(mask)

    logo = Image.open(LOGO).convert('RGBA')
    # El logo original ocupa ~63% del lienzo: lo mantenemos igual.
    logo = logo.resize((int(size * 0.92),) * 2, Image.LANCZOS)
    off = (size - logo.width) // 2
    bg.alpha_composite(logo, (off, off))
    return bg


def foreground() -> Image.Image:
    """Capa frontal del icono adaptativo (safe zone: logo al 68%)."""
    size = 1024
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    logo = Image.open(LOGO).convert('RGBA')
    logo = logo.resize((int(size * 0.68),) * 2, Image.LANCZOS)
    # Solo la parte saturada del logo, sin el fondo, para que el gradiente
    # del fondo adaptativo se vea a través.
    px = logo.load()
    for y in range(logo.height):
        for x in range(logo.width):
            r, g, b, a = px[x, y]
            mx, mn = max(r, g, b), min(r, g, b)
            keep = mx > 90 and (mx - mn) > 40
            px[x, y] = (r, g, b, a if keep else 0)
    off = (size - logo.width) // 2
    canvas.alpha_composite(logo, (off, off))
    return canvas


def monochrome() -> Image.Image:
    """Icono monocromo (themed icons de Android 13+): silueta en blanco."""
    fg = foreground()
    alpha = fg.getchannel('A').point(lambda v: 255 if v > 70 else 0)
    mono = Image.new('RGBA', fg.size, (255, 255, 255, 0))
    mono.putalpha(alpha)
    return mono


def main() -> int:
    if not LOGO.exists():
        print(f'Falta el logo: {LOGO}')
        return 1
    square = color_square()
    fg = foreground()
    mono = monochrome()

    for folder, px in DENSITIES.items():
        out = RES / f'mipmap-{folder}'
        out.mkdir(parents=True, exist_ok=True)
        square.resize((px, px), Image.LANCZOS).save(out / 'ic_launcher.png')
        square.resize((px, px), Image.LANCZOS).save(out / 'ic_launcher_round.png')
        fg.resize((px * 2, px * 2), Image.LANCZOS).save(out / 'ic_launcher_foreground.png')
        mono.resize((px * 2, px * 2), Image.LANCZOS).save(out / 'ic_launcher_monochrome.png')
        print('ok', folder)

    app_icon = ROOT / 'assets/branding/audixa_icon.png'
    square.resize((512, 512), Image.LANCZOS).save(app_icon)
    print('ok', app_icon.relative_to(ROOT))
    return 0


if __name__ == '__main__':
    sys.exit(main())
