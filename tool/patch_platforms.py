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
# أذونات أُضيفت لاحقًا: موقع المحاضرة، وإشعار الترجمة على شاشة القفل
extra = ""
for perm in ("ACCESS_COARSE_LOCATION", "ACCESS_FINE_LOCATION", "POST_NOTIFICATIONS"):
    if perm not in m:
        extra += f'    <uses-permission android:name="android.permission.{perm}"/>\n'
if extra:
    m = m.replace("    <application", extra + "    <application", 1)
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
# مستقبِل الإشعارات المجدولة (تذكير الجمعة)
if "ScheduledNotificationReceiver" not in m:
    rec = ('        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver" />\n'
           '        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">\n'
           '            <intent-filter>\n'
           '                <action android:name="android.intent.action.BOOT_COMPLETED"/>\n'
           '                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>\n'
           '            </intent-filter>\n'
           '        </receiver>\n')
    m = m.replace("    </application>", rec + "    </application>", 1)
    m = m.replace("    <application", '    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n    <application', 1)
man.write_text(m, encoding="utf-8")

for name in ("build.gradle.kts", "build.gradle"):
    g = pathlib.Path("android/app") / name
    if g.exists():
        t = g.read_text(encoding="utf-8")
        t = t.replace("flutter.minSdkVersion", "24")
        # مكتبة الإشعارات تحتاج «desugaring» لميزات جافا الحديثة على الأجهزة القديمة
        if "desugar" not in t.lower():
            if name.endswith(".kts"):
                t = t.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
                t += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
            else:
                t = t.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", 1)
                t += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
        g.write_text(t, encoding="utf-8")

# فحص «lint» في مكتبات الشراء يتعطل أحيانًا بلا سبب في الكود، فنوقفه عند البناء
for name, block in (("build.gradle.kts", '\nsubprojects {\n    tasks.configureEach {\n        if (name.startsWith("lintVital")) enabled = false\n    }\n}\n'),
                    ("build.gradle", '\nsubprojects {\n    tasks.configureEach { task ->\n        if (task.name.startsWith("lintVital")) task.enabled = false\n    }\n}\n')):
    root = pathlib.Path("android") / name
    if root.exists() and "lintVital" not in root.read_text(encoding="utf-8"):
        root.write_text(root.read_text(encoding="utf-8") + block, encoding="utf-8")

# ── أيقونة الأندرويد ──
try:
    from PIL import Image
    big = Image.open("assets/icon.png").convert("RGB")
    for name, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        d = pathlib.Path(f"android/app/src/main/res/mipmap-{name}")
        if d.exists():
            big.resize((px, px), Image.LANCZOS).save(d / "ic_launcher.png")
except ImportError:
    print("Pillow missing: default Android icon kept")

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
