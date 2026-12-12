"""يرسم أيقونة «ترجمة المسجد»: مسجد عاجي على خلفية ذهبية مائلة إلى الرمادي.
يُشغَّل مرة واحدة وتُحفظ النتيجة في assets/icon.png."""
import math
import sys

from PIL import Image, ImageDraw, ImageFilter

N = 1024
S = 4  # رسم بدقة أعلى ثم تصغير لنعومة الحواف
W = N * S


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(len(a)))


def background():
    # ذهبي مائل إلى الرمادي: أفتح في الأعلى، وأعمق في الأسفل، مع ضوء ناعم
    top, bottom = (196, 182, 148), (128, 117, 92)
    g = Image.new('RGB', (1, 256))
    for y in range(256):
        g.putpixel((0, y), lerp(top, bottom, (y / 255) ** 1.1))
    bg = g.resize((N, N), Image.BICUBIC)
    glow = Image.new('L', (N, N), 0)
    ImageDraw.Draw(glow).ellipse([N * 0.12, N * 0.02, N * 0.88, N * 0.62], fill=70)
    glow = glow.filter(ImageFilter.GaussianBlur(N * 0.12))
    light = Image.new('RGB', (N, N), (236, 226, 198))
    return Image.composite(light, bg, glow)


PROFILE = [(0.0, 0.84), (0.12, 1.0), (0.30, 1.07), (0.48, 0.98), (0.64, 0.72),
           (0.78, 0.40), (0.90, 0.15), (1.0, 0.0)]


def _profile(t):
    """عرض القبّة عند الارتفاع t، بمنحنى ناعم يمرّ بنقاط PROFILE."""
    P = PROFILE
    for i in range(len(P) - 1):
        if P[i][0] <= t <= P[i + 1][0]:
            p0 = P[max(i - 1, 0)][1]
            p1, p2 = P[i][1], P[i + 1][1]
            p3 = P[min(i + 2, len(P) - 1)][1]
            u = (t - P[i][0]) / (P[i + 1][0] - P[i][0])
            return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u
                          + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)
    return 0.0


def onion(cx, base_y, half_w, height, steps=200):
    """قبّة بصلية: تنتفخ ثم تضيق إلى رأس مدبّب."""
    pts = [(cx + half_w * max(_profile(i / steps), 0), base_y - height * i / steps) for i in range(steps + 1)]
    left = [(2 * cx - x, y) for x, y in reversed(pts)]
    return pts + left


def arch(d, x0, x1, y_bottom, y_spring, fill):
    """نافذة أو باب بقوس مدبّب."""
    w = x1 - x0
    d.rectangle([x0, y_spring, x1, y_bottom], fill=fill)
    pts = []
    for i in range(61):
        a = math.pi * i / 60
        x = x0 + w / 2 - math.cos(a) * w / 2
        y = y_spring - math.sin(a) ** 0.85 * w * 0.78
        pts.append((x, y))
    d.polygon(pts, fill=fill)


def mosque():
    u = W / 100
    ivory = (250, 246, 236, 255)
    shade = (226, 216, 192, 255)
    hole = (0, 0, 0, 0)
    gold = (214, 178, 96, 255)
    img = Image.new('RGBA', (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # المئذنتان
    for cx in (17.5, 82.5):
        x = cx * u
        d.rectangle([x - 3.1 * u, 36 * u, x + 3.1 * u, 80 * u], fill=ivory)
        d.rectangle([x - 4.6 * u, 44 * u, x + 4.6 * u, 46.2 * u], fill=ivory)  # الشرفة
        d.rectangle([x - 4.6 * u, 60 * u, x + 4.6 * u, 62.2 * u], fill=ivory)
        d.rectangle([x - 2.2 * u, 30 * u, x + 2.2 * u, 36 * u], fill=ivory)
        d.polygon(onion(x, 30.5 * u, 2.6 * u, 8.5 * u), fill=ivory)
        d.rectangle([x - 0.35 * u, 18.6 * u, x + 0.35 * u, 22.6 * u], fill=gold)
        d.ellipse([x - 0.9 * u, 17.2 * u, x + 0.9 * u, 19 * u], fill=gold)
        for wy in (50, 66):
            arch(d, x - 1.1 * u, x + 1.1 * u, (wy + 4) * u, (wy + 1.6) * u, hole)

    # البيت والقبّتان الجانبيتان
    d.rectangle([27 * u, 56 * u, 73 * u, 80 * u], fill=ivory)
    for cx in (33.5, 66.5):
        d.polygon(onion(cx * u, 56.5 * u, 6.2 * u, 12 * u), fill=ivory)
        d.rectangle([(cx - 0.3) * u, 41 * u, (cx + 0.3) * u, 45 * u], fill=gold)

    # القبّة الكبرى ورقبتها
    d.rectangle([37 * u, 48 * u, 63 * u, 57 * u], fill=ivory)
    d.polygon(onion(50 * u, 49 * u, 13.8 * u, 27 * u), fill=ivory)
    # خط ظلّ رفيع تحت القبّة يفصلها عن رقبتها
    d.rectangle([37 * u, 48.4 * u, 63 * u, 49.2 * u], fill=shade)

    # الهلال فوق القبّة
    cy = 14.4 * u
    d.rectangle([49.6 * u, 16.6 * u, 50.4 * u, 22.6 * u], fill=gold)
    d.ellipse([48.9 * u, 19.2 * u, 51.1 * u, 21.4 * u], fill=gold)
    d.ellipse([47.2 * u, cy - 2.8 * u, 52.8 * u, cy + 2.8 * u], fill=gold)
    d.ellipse([48.5 * u, cy - 3.3 * u, 53.7 * u, cy + 2.3 * u], fill=hole)

    # نوافذ رقبة القبّة
    for x in (41, 46, 54, 59):
        arch(d, (x - 0.9) * u, (x + 0.9) * u, 55 * u, 52.6 * u, hole)

    # الباب الكبير والنوافذ
    arch(d, 44 * u, 56 * u, 80 * u, 69 * u, hole)
    for x in (32.5, 67.5):
        arch(d, (x - 2.2) * u, (x + 2.2) * u, 74 * u, 68 * u, hole)

    # الأرضية
    d.rounded_rectangle([12 * u, 80 * u, 88 * u, 82.2 * u], radius=1.1 * u, fill=ivory)
    return img.resize((N, N), Image.LANCZOS)


def build(path):
    bg = background()
    m = mosque()
    # ظل ناعم تحت المسجد
    alpha = m.split()[3]
    shadow = Image.new('RGBA', (N, N), (60, 48, 28, 0))
    shadow.putalpha(alpha.point(lambda a: int(a * 0.45)))
    shadow = shadow.filter(ImageFilter.GaussianBlur(14))
    canvas = bg.convert('RGBA')
    canvas.alpha_composite(shadow, (0, 12))
    canvas.alpha_composite(m)
    canvas.convert('RGB').save(path)


if __name__ == '__main__':
    build(sys.argv[1] if len(sys.argv) > 1 else 'assets/icon.png')
