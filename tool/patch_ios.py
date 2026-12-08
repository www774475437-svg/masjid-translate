"""يجهّز مشروع الآيفون الذي أنشأه flutter create: الاسم، الأذونات، التوقيع، الأيقونة."""
import os
import pathlib
import plistlib
import re

BUNDLE = os.environ.get('BUNDLE_ID', 'com.abualathari.masjidTranslate')
TEAM = os.environ.get('APPLE_TEAM_ID', '')
PROFILE = os.environ.get('PROFILE_NAME', '')
MIN_IOS = '16.0'  # مكتبة ترجمة جوجل على الجهاز تحتاج نسخة حديثة

ios = pathlib.Path('ios')

# ---------- Info.plist ----------
p = ios / 'Runner/Info.plist'
d = plistlib.loads(p.read_bytes())
d['CFBundleDisplayName'] = 'ترجمة المسجد'
d['CFBundleName'] = 'MasjidTranslate'
d['CFBundleDevelopmentRegion'] = 'ar'
d['CFBundleLocalizations'] = ['ar', 'en']
d['ITSAppUsesNonExemptEncryption'] = False
d['UIBackgroundModes'] = ['audio']  # يستمر التسجيل والترجمة لو انطفأت الشاشة
d['NSMicrophoneUsageDescription'] = 'يستمع التطبيق إلى المحاضر ليحوّل كلامه إلى نص ويترجمه، ويسجّل الصوت لتعيد سماعه.'
d['NSSpeechRecognitionUsageDescription'] = 'يحوّل التطبيق كلام المحاضر إلى نص ليترجمه إلى العربية.'
d['UISupportedInterfaceOrientations'] = ['UIInterfaceOrientationPortrait']
d.pop('UISupportedInterfaceOrientations~ipad', None)
p.write_bytes(plistlib.dumps(d))

# ---------- الحد الأدنى للنظام ----------
pod = ios / 'Podfile'
if pod.exists():
    s = pod.read_text()
    s = re.sub(r"#?\s*platform :ios, '[\d.]+'", f"platform :ios, '{MIN_IOS}'", s, count=1)
    pod.write_text(s)
fw = ios / 'Flutter/AppFrameworkInfo.plist'
if fw.exists():
    t = fw.read_text()
    t = re.sub(r'(<key>MinimumOSVersion</key>\s*<string>)[0-9.]+(</string>)', rf'\g<1>{MIN_IOS}\2', t)
    fw.write_text(t)

# ---------- مشروع Xcode: الفريق والتوقيع اليدوي بملف التعريف ----------
pbx = ios / 'Runner.xcodeproj/project.pbxproj'
s = pbx.read_text()
s = re.sub(r'IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;', f'IPHONEOS_DEPLOYMENT_TARGET = {MIN_IOS};', s)
s = re.sub(r'TARGETED_DEVICE_FAMILY = "[\d,]+";', 'TARGETED_DEVICE_FAMILY = "1";', s)  # آيفون فقط في الإصدار الأول
anchor = f'PRODUCT_BUNDLE_IDENTIFIER = {BUNDLE};'
assert anchor in s, 'لم أجد معرّف التطبيق في مشروع Xcode'
extra = anchor
if TEAM:
    extra += f'\n\t\t\t\tDEVELOPMENT_TEAM = {TEAM};'
if TEAM and PROFILE:
    extra += ('\n\t\t\t\tCODE_SIGN_STYLE = Manual;'
              '\n\t\t\t\t"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "Apple Distribution";'
              f'\n\t\t\t\tPROVISIONING_PROFILE_SPECIFIER = "{PROFILE}";')
s = s.replace(anchor, extra)
pbx.write_text(s)

# ---------- الأيقونة (1024 بدون شفافية، يرسمها السكربت) ----------
from PIL import Image, ImageDraw  # noqa: E402


def draw_icon(size=1024):
    S = 4  # رسم بدقة أعلى ثم تصغير لنعومة الحواف
    n = size * S
    img = Image.new('RGB', (n, n), (18, 78, 58))
    g = ImageDraw.Draw(img)
    gold = (226, 190, 110)
    white = (247, 244, 233)
    u = n / 100.0

    def box(x0, y0, x1, y1):
        return [x0 * u, y0 * u, x1 * u, y1 * u]

    # قبّة
    g.pieslice(box(26, 30, 74, 78), 180, 360, fill=white)
    g.rectangle(box(26, 54, 74, 72), fill=white)
    g.rectangle(box(20, 72, 80, 78), fill=white)
    # كرة وهلال صغير فوق القبّة
    g.ellipse(box(47.5, 20, 52.5, 25), fill=gold)
    g.rectangle(box(49.2, 24, 50.8, 31), fill=gold)
    # مئذنتان
    for cx in (14, 86):
        g.rectangle(box(cx - 3.2, 40, cx + 3.2, 78), fill=white)
        g.polygon([(( cx - 4.5) * u, 40 * u), ((cx + 4.5) * u, 40 * u), (cx * u, 30 * u)], fill=white)
        g.ellipse(box(cx - 1.4, 26.5, cx + 1.4, 29.3), fill=gold)
    # باب القبّة
    g.pieslice(box(43, 56, 57, 72), 180, 360, fill=(18, 78, 58))
    g.rectangle(box(43, 64, 57, 78), fill=(18, 78, 58))
    # خط ذهبي أسفل
    g.rectangle(box(12, 80, 88, 82), fill=gold)
    return img.resize((size, size), Image.LANCZOS)


big = draw_icon()
ic = ios / 'Runner/Assets.xcassets/AppIcon.appiconset'
import json  # noqa: E402

for e in json.loads((ic / 'Contents.json').read_text())['images']:
    if 'filename' not in e:
        continue
    px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
    big.resize((px, px), Image.LANCZOS).save(ic / e['filename'])

print('ios patched:', 'team' if TEAM else 'no team', '| profile' if PROFILE else '| no profile')
