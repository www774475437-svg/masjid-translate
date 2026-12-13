import 'dart:math' as math;

import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pro.dart';

/// لغة يمكن أن تكون لغة المحاضر أو لغة الترجمة.
class SourceLang {
  final String code; // رمز داخلي
  final String nameAr;
  final String native; // اسمها بأهلها
  final String sttLocale; // لمحرّك الجهاز
  final String? deepgramCode; // لمحرّك Deepgram (null إن لم يدعمها)
  final TranslateLanguage mlkit; // للترجمة على الجهاز
  final String englishName; // لطلب الترجمة من Gemini
  final bool rtl;

  const SourceLang(this.code, this.nameAr, this.native, this.sttLocale, this.deepgramCode, this.mlkit,
      this.englishName,
      {this.rtl = false});
}

const sourceLangs = <SourceLang>[
  SourceLang('en', 'الإنجليزية', 'English', 'en_US', 'en', TranslateLanguage.english, 'English'),
  SourceLang('ar', 'العربية', 'العربية', 'ar_SA', 'ar', TranslateLanguage.arabic, 'Arabic', rtl: true),
  SourceLang('fr', 'الفرنسية', 'Français', 'fr_FR', 'fr', TranslateLanguage.french, 'French'),
  SourceLang('es', 'الإسبانية', 'Español', 'es_ES', 'es', TranslateLanguage.spanish, 'Spanish'),
  SourceLang('de', 'الألمانية', 'Deutsch', 'de_DE', 'de', TranslateLanguage.german, 'German'),
  SourceLang('tr', 'التركية', 'Türkçe', 'tr_TR', 'tr', TranslateLanguage.turkish, 'Turkish'),
  SourceLang('ur', 'الأردية', 'اردو', 'ur_PK', 'ur', TranslateLanguage.urdu, 'Urdu', rtl: true),
  SourceLang('fa', 'الفارسية', 'فارسی', 'fa_IR', 'fa', TranslateLanguage.persian, 'Persian', rtl: true),
  SourceLang('id', 'الإندونيسية', 'Indonesia', 'id_ID', 'id', TranslateLanguage.indonesian, 'Indonesian'),
  SourceLang('ms', 'الملايوية', 'Melayu', 'ms_MY', 'ms', TranslateLanguage.malay, 'Malay'),
  SourceLang('hi', 'الهندية', 'हिन्दी', 'hi_IN', 'hi', TranslateLanguage.hindi, 'Hindi'),
  SourceLang('bn', 'البنغالية', 'বাংলা', 'bn_BD', 'bn', TranslateLanguage.bengali, 'Bengali'),
  SourceLang('ru', 'الروسية', 'Русский', 'ru_RU', 'ru', TranslateLanguage.russian, 'Russian'),
  SourceLang('zh', 'الصينية', '中文', 'zh_CN', 'zh', TranslateLanguage.chinese, 'Chinese'),
  SourceLang('ja', 'اليابانية', '日本語', 'ja_JP', 'ja', TranslateLanguage.japanese, 'Japanese'),
  SourceLang('it', 'الإيطالية', 'Italiano', 'it_IT', 'it', TranslateLanguage.italian, 'Italian'),
  SourceLang('sw', 'السواحيلية', 'Kiswahili', 'sw_KE', null, TranslateLanguage.swahili, 'Swahili'),
];

SourceLang langOf(String code) => sourceLangs.firstWhere((l) => l.code == code, orElse: () => sourceLangs.first);

class AppSettings {
  /// 'device' = محرّك الهاتف المجاني (بلا تسجيل صوت)
  /// 'deepgram' = المحرّك القوي عبر الإنترنت مع تسجيل الصوت (الافتراضي)
  String engine;

  /// الترجمة الدقيقة بعد اكتمال الجملة: 'gemini' (الافتراضي) أو 'device'
  String trEngine;
  String deepgramKey;
  String geminiKey;
  String sourceLang;
  String targetLang;
  double fontSize;

  /// تسجيل صوت المحاضرة وحفظه على الهاتف.
  bool recordAudio;

  /// لغة الواجهة: auto (لغة الهاتف) أو رمز لغة.
  String uiLang;

  /// المظهر: system (حسب الجهاز) / light / dark
  String theme;

  /// إظهار النص الأصلي صغيرًا تحت الترجمة أثناء المحاضرة.
  bool showSrcLive;

  /// إبقاء الشاشة مضيئة طوال المحاضرة.
  bool keepScreenOn;
  bool lockScreen; // الجملة الحالية على شاشة القفل
  String denoise; // auto | strong | off
  bool speak; // قراءة الترجمة بصوت في السماعة
  bool fridayReminder;
  int fridayMinutes; // وقت التذكير بالدقائق من أول اليوم

  /// التعرّف على الآيات التي يقرؤها الخطيب وإظهار نصها وتفسيرها.
  bool quranDetect;

  AppSettings({
    this.engine = 'device',
    this.trEngine = 'device',
    this.deepgramKey = '',
    this.geminiKey = '',
    this.sourceLang = 'en',
    this.targetLang = 'ar',
    this.recordAudio = true,
    this.uiLang = 'auto',
    this.fontSize = 20,
    this.theme = 'system',
    this.showSrcLive = false,
    this.keepScreenOn = true,
    this.lockScreen = true,
    this.denoise = 'auto',
    this.speak = false,
    this.fridayReminder = false,
    this.fridayMinutes = 690,
    this.quranDetect = true,
  });

  SourceLang get lang => langOf(sourceLang);
  SourceLang get target => langOf(targetLang);

  /// المحرّك القوي يعمل بلا مفتاح (عبر خادم التطبيق)، أو بمفتاح المستخدم إن وضعه.
  /// بلا مفتاح شخصي: للمشترك، أو ما بقي من الساعة المجانية، أو حتى نهاية المحاضرة الجارية.
  bool get usesDeepgram =>
      engine == 'deepgram' && lang.deepgramCode != null && (deepgramKey.trim().isNotEmpty || _proOk);
  bool get usesGemini => trEngine == 'gemini' && (geminiKey.trim().isNotEmpty || _proOk);
  bool get _proOk => Pro.I.canUse || Pro.I.lectureGrace;

  /// اختار المستخدم المحرّك الأقوى (Deepgram أو Gemini).
  bool get wantsStrong => engine == 'deepgram' || trEngine == 'gemini';

  /// يُحسب وقته من الساعة المجانية: الأقوى بلا مفتاح شخصي.
  bool get metered =>
      (engine == 'deepgram' && lang.deepgramCode != null && deepgramKey.trim().isEmpty) ||
      (trEngine == 'gemini' && geminiKey.trim().isEmpty);

  void setStrong(bool on) {
    engine = on ? 'deepgram' : 'device';
    trEngine = on ? 'gemini' : 'device';
  }

  void swap() {
    final t = sourceLang;
    sourceLang = targetLang;
    targetLang = t;
  }

  /// عند أول فتح تُختار اللغتان حسب لغة الهاتف (انظر I18n.defaultPair).
  static Future<AppSettings> load({(String, String)? firstPair}) async {
    final p = await SharedPreferences.getInstance();
    final first = !(p.getBool('firstRunDone') ?? false) && p.getString('sourceLang') == null;
    final s = await _read(p);
    if (first && firstPair != null) {
      s.sourceLang = firstPair.$1;
      s.targetLang = firstPair.$2;
      await s.save();
    }
    return s;
  }

  static Future<AppSettings> _read(SharedPreferences p) async {
    return AppSettings(
      engine: p.getString('engine3') ?? 'device',
      trEngine: p.getString('trEngine3') ?? 'device',
      deepgramKey: p.getString('deepgramKey') ?? '',
      geminiKey: p.getString('geminiKey') ?? '',
      sourceLang: p.getString('sourceLang') ?? 'en',
      targetLang: p.getString('targetLang') ?? 'ar',
      recordAudio: p.getBool('recordAudio') ?? true,
      uiLang: p.getString('uiLang') ?? 'auto',
      // الحجم القديم 24 كان كبيرًا: يصير 20 مرة واحدة، ثم يبقى ما يختاره المستخدم
      fontSize: (p.getBool('fontV2') ?? false) ? (p.getDouble('fontSize') ?? 20) : math.min(p.getDouble('fontSize') ?? 20, 20),
      theme: p.getString('theme') ?? 'system',
      showSrcLive: p.getBool('showSrcLive') ?? false,
      keepScreenOn: p.getBool('keepScreenOn') ?? true,
      lockScreen: p.getBool('lockScreen') ?? true,
      denoise: p.getString('denoise') ?? 'auto',
      speak: p.getBool('speak') ?? false,
      fridayReminder: p.getBool('fridayReminder') ?? false,
      fridayMinutes: p.getInt('fridayMinutes') ?? 690,
      quranDetect: p.getBool('quranDetect') ?? true,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('engine3', engine);
    await p.setString('trEngine3', trEngine);
    await p.setString('deepgramKey', deepgramKey.trim());
    await p.setString('geminiKey', geminiKey.trim());
    await p.setString('sourceLang', sourceLang);
    await p.setString('targetLang', targetLang);
    await p.setBool('recordAudio', recordAudio);
    await p.setString('uiLang', uiLang);
    await p.setBool('firstRunDone', true);
    await p.setDouble('fontSize', fontSize);
    await p.setBool('fontV2', true);
    await p.setString('theme', theme);
    await p.setBool('showSrcLive', showSrcLive);
    await p.setBool('keepScreenOn', keepScreenOn);
    await p.setBool('lockScreen', lockScreen);
    await p.setString('denoise', denoise);
    await p.setBool('speak', speak);
    await p.setBool('fridayReminder', fridayReminder);
    await p.setInt('fridayMinutes', fridayMinutes);
    await p.setBool('quranDetect', quranDetect);
  }
}
