"""يضيف الأذونات واسم التطبيق بعد أن ينشئ flutter create ملفات المنصات."""
import pathlib
import re

APP_NAME = "ترجمة المسجد"

# ── أندرويد ──
man = pathlib.Path("android/app/src/main/AndroidManifest.xml")
m = man.read_text(encoding="utf-8")
if "RECORD_AUDIO" not in m:
    perms = (
        '    <uses-permission android:name="android.permission.RECORD_AUDIO"/>\n'
        '    <uses-permission android:name="android.permission.INTERNET"/>\n'
        '    <uses-permission android:name="android.permission.WAKE_LOCK"/>\n'
    )
    m = m.replace("    <application", perms + "    <application", 1)
m = re.sub(r'android:label="[^"]*"', f'android:label="{APP_NAME}"', m, count=1)
speech_q = (
    "        <intent>\n"
    '            <action android:name="android.speech.RecognitionService" />\n'
    "        </intent>\n"
)
if "RecognitionService" not in m:
    if "<queries>" in m:
        m = m.replace("<queries>", "<queries>\n" + speech_q, 1)
    else:
        m = m.replace("</manifest>", "    <queries>\n" + speech_q + "    </queries>\n</manifest>", 1)
man.write_text(m, encoding="utf-8")

for name in ("build.gradle.kts", "build.gradle"):
    g = pathlib.Path("android/app") / name
    if g.exists():
        t = g.read_text(encoding="utf-8")
        t = t.replace("flutter.minSdkVersion", "24")
        g.write_text(t, encoding="utf-8")

# ── آيفون (للمستقبل) ──
plist = pathlib.Path("ios/Runner/Info.plist")
if plist.exists():
    p = plist.read_text(encoding="utf-8")
    extra = ""
    if "NSMicrophoneUsageDescription" not in p:
        extra += "\t<key>NSMicrophoneUsageDescription</key>\n\t<string>يستمع التطبيق إلى المحاضر ليترجم كلامه.</string>\n"
    if "NSSpeechRecognitionUsageDescription" not in p:
        extra += "\t<key>NSSpeechRecognitionUsageDescription</key>\n\t<string>يحوّل التطبيق كلام المحاضر إلى نص ليترجمه.</string>\n"
    p = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", rf"\g<1>{APP_NAME}\g<2>", p)
    p = p.replace("<dict>", "<dict>\n" + extra, 1)
    plist.write_text(p, encoding="utf-8")

print("patched")
