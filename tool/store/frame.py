#!/usr/bin/env python3
"""صور المتجر وفيديو المعاينة من لقطات المحاكي (raw/<lang>/…).

لكل لغة: خمس صور 1320×2868 (آيفون 6.9 بوصة) فيها عنوان وسطر بلغة الصورة، والهاتف مائل قليلًا،
وفيديو 886×1920 (بطاقة افتتاح، ثم الترجمة المباشرة، ثم بطاقة ختام) مع مسار صوت صامت كما تطلب أبل.
النتائج في store-media/<lang>/apple/NN-shot.png و store-media/<lang>/video/preview-886x1920.mp4"""
import base64, pathlib, subprocess, sys

from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tool' / 'store'))
from listing import L, SHOTS  # noqa: E402

RAW = ROOT / 'raw'
OUT = ROOT / 'store-media'
RTL = {'ar', 'ur', 'fa'}
FONTS = "T, 'Noto Sans', 'Noto Sans Arabic', 'Noto Nastaliq Urdu', 'Noto Sans Devanagari', 'Noto Sans Bengali', 'Noto Sans CJK SC', 'Noto Sans CJK JP', sans-serif"


def b64(p):
    return base64.b64encode(pathlib.Path(p).read_bytes()).decode()


FONT_CSS = f'''@font-face{{font-family:T;src:url(data:font/ttf;base64,{b64(ROOT / 'assets/fonts/Tajawal-Bold.ttf')});font-weight:800}}
@font-face{{font-family:T;src:url(data:font/ttf;base64,{b64(ROOT / 'assets/fonts/Tajawal-Medium.ttf')});font-weight:500}}'''
ICON = b64(ROOT / 'assets/icon.png')


def shot_html(lang, png, title, sub, w, h, n):
    rtl = lang in RTL
    tilt = 1 if (n % 2 == 0) != rtl else -1  # تتناوب الميلة بين الصور
    phone_h = h * 0.74
    phone_w = phone_h * 1320 / 2868
    pad = phone_w * 0.035
    big = round(w * 0.082)
    return f'''<!doctype html><html dir="{'rtl' if rtl else 'ltr'}" lang="{lang}"><head><meta charset="utf-8"><style>
{FONT_CSS}
html,body{{margin:0;width:{w}px;height:{h}px;overflow:hidden}}
body{{font-family:{FONTS};background:
  radial-gradient(70% 45% at 50% 8%,rgba(255,255,255,.85),rgba(255,255,255,0) 70%),
  linear-gradient(180deg,#F4F8FF 0%,#E3ECFC 55%,#CFDDF8 100%);
  display:flex;flex-direction:column;align-items:center;position:relative}}
.arc{{position:absolute;left:50%;bottom:-{round(w*0.35)}px;width:{round(w*1.5)}px;height:{round(w*1.0)}px;transform:translateX(-50%);
  border-radius:50% 50% 0 0;background:linear-gradient(180deg,rgba(46,107,230,.16),rgba(123,97,255,.06))}}
h1{{margin:{round(h*0.058)}px {round(w*0.07)}px 0;font-size:{big}px;font-weight:800;color:#0E1F3D;text-align:center;line-height:1.22}}
p{{margin:{round(h*0.013)}px {round(w*0.09)}px 0;font-size:{round(big*0.46)}px;font-weight:500;color:#4D5F80;text-align:center;line-height:1.5}}
.stage{{flex:none;margin-top:{round(h*0.045)}px;perspective:{round(w*4)}px}}
.phone{{width:{phone_w:.0f}px;height:{phone_h:.0f}px;border-radius:{round(phone_w*0.155)}px;background:#0E1424;padding:{pad:.0f}px;box-sizing:content-box;
  transform:rotateY({tilt*-9}deg) rotateZ({tilt*2.2}deg);transform-origin:50% 60%;
  box-shadow:{tilt*28}px 46px 70px rgba(20,45,110,.30),0 0 0 2px #8FA8D8,inset 0 0 0 2px #2A3550;position:relative}}
.phone img{{width:100%;height:100%;object-fit:cover;border-radius:{round(phone_w*0.125)}px;display:block}}
.island{{position:absolute;top:{pad + phone_w*0.028:.0f}px;left:50%;transform:translateX(-50%);width:{phone_w*0.30:.0f}px;height:{phone_w*0.085:.0f}px;border-radius:99px;background:#000}}
</style></head><body><div class="arc"></div><h1>{title}</h1><p>{sub}</p>
<div class="stage"><div class="phone"><img src="data:image/png;base64,{b64(png)}"><div class="island"></div></div></div></body></html>'''


def card_html(lang, w, h, ending=False):
    v = L[lang]
    rtl = lang in RTL
    line = v['caps'][4][1] if ending else v['sub']
    return f'''<!doctype html><html dir="{'rtl' if rtl else 'ltr'}"><head><meta charset="utf-8"><style>
{FONT_CSS}
html,body{{margin:0;width:{w}px;height:{h}px;overflow:hidden}}
body{{font-family:{FONTS};background:linear-gradient(180deg,#F4F8FF,#CFDDF8);display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center}}
.ic{{width:{round(w*0.36)}px;height:{round(w*0.36)}px;border-radius:{round(w*0.08)}px;background:url(data:image/png;base64,{ICON}) center/cover;box-shadow:0 24px 50px rgba(20,45,110,.28)}}
h1{{margin:{round(w*0.08)}px {round(w*0.08)}px 0;font-size:{round(w*0.085)}px;font-weight:800;color:#0E1F3D;line-height:1.2}}
p{{margin:{round(w*0.03)}px {round(w*0.1)}px 0;font-size:{round(w*0.046)}px;font-weight:500;color:#4D5F80;line-height:1.5}}
</style></head><body><div class="ic"></div><h1>{v['name']}</h1><p>{line}</p></body></html>'''


def render(b, html, w, h, path, scale=1):
    c = b.new_context(viewport={'width': w, 'height': h}, device_scale_factor=scale)
    pg = c.new_page()
    pg.set_content(html, wait_until='load')
    pg.wait_for_timeout(500)
    pg.screenshot(path=str(path))
    c.close()


def video(lang, b):
    mov = RAW / lang / 'live.mov'
    if not mov.exists():
        return
    d = OUT / lang / 'video'
    d.mkdir(parents=True, exist_ok=True)
    intro, outro = d / 'intro.png', d / 'outro.png'
    render(b, card_html(lang, 886, 1920), 886, 1920, intro)
    render(b, card_html(lang, 886, 1920, ending=True), 886, 1920, outro)
    out = d / 'preview-886x1920.mp4'
    # أول لحظة يتغيّر فيها المشهد = بداية الكلام؛ نبدأ قبلها بنصف ثانية
    probe = subprocess.run(['ffmpeg', '-hide_banner', '-i', str(mov), '-vf', "fps=10,select='gt(scene,0.006)',showinfo", '-f', 'null', '-'],
                           capture_output=True, text=True).stderr
    import re
    times = [float(x) for x in re.findall(r'pts_time:([0-9.]+)', probe)]
    start = min(12.0, max(0.0, (times[0] if times else 2.0) - 0.5))
    print(lang, 'speech starts at', start, flush=True)
    # 2.5 ث افتتاح، ثم 23 ث من التسجيل (من بداية الكلام)، ثم 2.5 ث ختام = 28 ث
    vf = (f'[0:v]scale=886:1920,setsar=1,fps=30,format=yuv420p[a];'
          f'[1:v]fps=30,tpad=stop_mode=clone:stop_duration=30,trim=start={start:.2f}:duration=23,setpts=PTS-STARTPTS,scale=886:-2,crop=886:1920:0:(ih-1920)/2,setsar=1,fps=30,format=yuv420p[b];'
          '[2:v]scale=886:1920,setsar=1,fps=30,format=yuv420p[c];[a][b][c]concat=n=3:v=1:a=0[v]')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error',
                    '-loop', '1', '-t', '2.5', '-i', str(intro), '-i', str(mov), '-loop', '1', '-t', '2.5', '-i', str(outro),
                    '-f', 'lavfi', '-t', '28', '-i', 'anullsrc=r=44100:cl=stereo',
                    '-filter_complex', vf, '-map', '[v]', '-map', '3:a',
                    '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '19', '-profile:v', 'high', '-r', '30',
                    '-c:a', 'aac', '-b:a', '128k', '-shortest', '-movflags', '+faststart', str(out)], check=True)
    intro.unlink()
    outro.unlink()
    print(lang, 'video', out.stat().st_size // 1024, 'KB', flush=True)


def main():
    langs = sys.argv[1].split(',') if len(sys.argv) > 1 else sorted(L)
    with sync_playwright() as p:
        b = p.chromium.launch()
        for lang in langs:
            if lang not in L or not (RAW / lang).exists():
                print('skip', lang)
                continue
            d = OUT / lang / 'apple'
            d.mkdir(parents=True, exist_ok=True)
            for n, (shot, (title, sub)) in enumerate(zip(SHOTS, L[lang]['caps']), 1):
                png = RAW / lang / f'{shot}.png'
                if not png.exists():
                    continue
                render(b, shot_html(lang, png, title, sub, 440, 956, n), 440, 956, d / f'{n:02d}-{shot}.png', scale=3)
                print(lang, n, shot, flush=True)
            video(lang, b)
        b.close()


if __name__ == '__main__':
    main()
