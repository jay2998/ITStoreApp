# Generates the bundled fallback placeholders used by AppAssets:
# flat navy background, subtle dot grid, simple outline icon.
#   python tool/make_placeholders.py
from PIL import Image, ImageDraw

NAVY = (11, 27, 46)        # AppColors.navy   #0B1B2E
NAVY_DOT = (26, 47, 74)    # lighter navy for the dot grid
ICON = (10, 123, 196)      # AppColors.primary #0A7BC4
ICON_DIM = (44, 82, 122)   # muted outline for secondary strokes
SS = 4                     # supersampling factor for antialiasing


def dot_grid(size, spacing=48, radius=3):
    img = Image.new('RGB', size, NAVY)
    d = ImageDraw.Draw(img)
    for y in range(spacing // 2, size[1], spacing):
        for x in range(spacing // 2, size[0], spacing):
            d.ellipse([x - radius, y - radius, x + radius, y + radius],
                      fill=NAVY_DOT)
    return img


def laptop(d, cx, cy, w, h, width=10):
    """Outline laptop: screen rect + base bar."""
    sw, sh = w, int(h * 0.72)
    x0, y0 = cx - sw // 2, cy - sh // 2 - int(h * 0.06)
    d.rounded_rectangle([x0, y0, x0 + sw, y0 + sh], radius=16,
                        outline=ICON, width=width)
    # inner screen inset
    inset = 22
    d.rounded_rectangle([x0 + inset, y0 + inset, x0 + sw - inset,
                         y0 + sh - inset], radius=8, outline=ICON_DIM,
                        width=max(4, width // 2))
    # base
    bh = max(16, h // 10)
    bx0, bx1 = cx - int(w * 0.62), cx + int(w * 0.62)
    by0, by1 = y0 + sh + 24, y0 + sh + 24 + bh
    d.rounded_rectangle([bx0, by0, bx1, by1], radius=bh // 2,
                        outline=ICON, width=width)
    # trackpad tick
    d.line([cx - 30, (by0 + by1) // 2, cx + 30, (by0 + by1) // 2],
           fill=ICON_DIM, width=max(4, width // 2))


def phone(d, cx, cy, w, h, width=10):
    """Outline phone: rounded rect + speaker line + home line."""
    pw = int(w * 0.62)
    x0, y0 = cx - pw // 2, cy - h // 2
    x1, y1 = cx + pw // 2, cy + h // 2
    d.rounded_rectangle([x0, y0, x1, y1], radius=pw // 8, outline=ICON,
                        width=width)
    # speaker slot
    slw = pw // 4
    d.line([cx - slw // 2, y0 + 34, cx + slw // 2, y0 + 34],
           fill=ICON_DIM, width=max(6, width - 2))
    # home indicator
    d.line([cx - pw // 6, y1 - 34, cx + pw // 6, y1 - 34],
           fill=ICON_DIM, width=max(6, width - 2))


def headphones(d, cx, cy, w, h, width=10):
    """Outline headphones: headband arc + two ear cups."""
    r = int(w * 0.44)
    box = [cx - r, cy - r + 40, cx + r, cy + r + 40]
    d.arc(box, start=180, end=360, fill=ICON, width=width)
    cup_w, cup_h = int(w * 0.20), int(h * 0.30)
    for side in (-1, 1):
        ex = cx + side * r
        cy0 = cy + 40
        d.rounded_rectangle(
            [ex - cup_w // 2 + side * width // 2, cy0 - cup_h // 3,
             ex + cup_w // 2 + side * width // 2, cy0 + cup_h * 2 // 3],
            radius=cup_w // 3, outline=ICON, width=width)


def render(path, size, icon_fn, box_ratio=0.42):
    big = dot_grid(tuple(s * SS for s in size))
    d = ImageDraw.Draw(big)
    w = int(size[0] * box_ratio) * SS
    h = int(size[1] * box_ratio) * SS
    icon_fn(d, big.width // 2, big.height // 2, w, h, width=10 * SS)
    big.resize(size, Image.LANCZOS).save(path, 'PNG', optimize=True)
    print('wrote', path, size)


if __name__ == '__main__':
    render('assets/images/placeholder_product.png', (1200, 1200), laptop)
    render('assets/images/placeholder_hero.png', (1600, 900), headphones)
    render('assets/images/placeholder_about.png', (1600, 900), phone)
