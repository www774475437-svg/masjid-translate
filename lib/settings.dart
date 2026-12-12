import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// لغة المحاضر. نبدأ بالإنجليزية، وتُضاف لغات أخرى هنا بسطر واحد لكل لغة.
class SourceLang {
  final String code; // رمز داخلي
  final String nameAr;
  final String sttLocale; // لمحرّك الجهاز
  final String deepgramCode; // لمحرّك Deepgram
  final TranslateLanguage mlkit; // للترجمة على الجهاز
  final String englishName; // لطلب الترجمة من Gemini

  const SourceLang(this.code, this.nameAr, this.sttLocale, this.deepgramCode,
      this.mlkit, this.englishName);
}

const sourceLangs = <SourceLang>[
  SourceLang('en', 'الإنجليزية', 'en_US', 'en', TranslateLanguage.english,
      'English'),
  // لاحقًا مثلًا:
  // SourceLang('fr', 'الفرنسية', 'fr_FR', 'fr', TranslateLanguage.french, 'French'),
  // SourceLang('ur', 'الأردية', 'ur_PK', 'ur', TranslateLanguage.urdu, 'Urdu'),
];

class AppSettings {
  /// 'device' = محرّك الهاتف المجاني (بلا تسجيل صوت)
  /// 'deepgram' = محرّك قوي عبر الإنترنت مع تسجيل الصوت
  String engine;
  String deepgramKey;
  String geminiKey;
  String sourceLang;
  double fontSize;

  /// المظهر: system (حسب الجهاز) / light / dark
  String theme;

  /// إظهار النص الأصلي صغيرًا تحت الترجمة أثناء المحاضرة.
  bool showSrcLive;

  /// إبقاء الشاشة مضيئة طوال المحاضرة.
  bool keepScreenOn;

  AppSettings({
    this.engine = 'device',
    this.deepgramKey = '',
    this.geminiKey = '',
    this.sourceLang = 'en',
    this.fontSize = 24,
    this.theme = 'system',
    this.showSrcLive = false,
    this.keepScreenOn = true,
  });

  SourceLang get lang =>
      sourceLangs.firstWhere((l) => l.code == sourceLang,
          orElse: () => sourceLangs.first);

  bool get usesDeepgram => engine == 'deepgram' && deepgramKey.isNotEmpty;

  static Future<AppSettings> load() async {
    final p = await SharedPreferences.getInstance();
    return AppSettings(
      engine: p.getString('engine') ?? 'device',
      deepgramKey: p.getString('deepgramKey') ?? '',
      geminiKey: p.getString('geminiKey') ?? '',
      sourceLang: p.getString('sourceLang') ?? 'en',
      fontSize: p.getDouble('fontSize') ?? 24,
      theme: p.getString('theme') ?? 'system',
      showSrcLive: p.getBool('showSrcLive') ?? false,
      keepScreenOn: p.getBool('keepScreenOn') ?? true,
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('engine', engine);
    await p.setString('deepgramKey', deepgramKey.trim());
    await p.setString('geminiKey', geminiKey.trim());
    await p.setString('sourceLang', sourceLang);
    await p.setDouble('fontSize', fontSize);
    await p.setString('theme', theme);
    await p.setBool('showSrcLive', showSrcLive);
    await p.setBool('keepScreenOn', keepScreenOn);
  }
}
