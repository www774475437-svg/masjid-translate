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
import sys  # noqa: E402
sys.path.insert(0, 'tool')
from ios_strings import write as write_strings  # noqa: E402

d['CFBundleLocalizations'] = write_strings(ios / 'Runner')
d['ITSAppUsesNonExemptEncryption'] = False
d['NSSupportsLiveActivities'] = True  # الجملة الحالية على شاشة القفل
d['UIBackgroundModes'] = ['audio']  # يستمر التسجيل والترجمة لو انطفأت الشاشة
d['NSMicrophoneUsageDescription'] = 'يستمع التطبيق إلى المحاضر ليحوّل كلامه إلى نص ويترجمه، ويسجّل الصوت لتعيد سماعه.'
d['NSSpeechRecognitionUsageDescription'] = 'يحوّل التطبيق كلام المحاضر إلى نص ليترجمه إلى العربية.'
d['NSLocationWhenInUseUsageDescription'] = 'يحفظ التطبيق مكان المحاضرة على الخريطة مع معلوماتها، إن طلبت ذلك.'
d['UISupportedInterfaceOrientations'] = ['UIInterfaceOrientationPortrait', 'UIInterfaceOrientationLandscapeLeft', 'UIInterfaceOrientationLandscapeRight']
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

# ---------- الأيقونة: assets/icon.png (رسمها tool/make_icon.py) ----------
import json  # noqa: E402

from PIL import Image  # noqa: E402

big = Image.open('assets/icon.png').convert('RGB')
ic = ios / 'Runner/Assets.xcassets/AppIcon.appiconset'
for e in json.loads((ic / 'Contents.json').read_text())['images']:
    if 'filename' not in e:
        continue
    px = round(float(e['size'].split('x')[0]) * int(e['scale'][0]))
    big.resize((px, px), Image.LANCZOS).save(ic / e['filename'])

print('ios patched:', 'team' if TEAM else 'no team', '| profile' if PROFILE else '| no profile')
