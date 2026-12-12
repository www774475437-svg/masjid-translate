import 'dart:ui' show PlatformDispatcher;

import 'i18n_en_ar.dart';
import 'i18n_more_a.dart';
import 'i18n_more_b.dart';
import 'settings.dart';

/// لغات واجهة التطبيق. كل لغة لها نصوصها، وما نقص منها يؤخذ من الإنجليزية.
const Map<String, Map<String, String>> kTables = {
  'ar': kAr, 'en': kEn, 'fr': kFr, 'es': kEs, 'de': kDe, 'it': kIt, 'tr': kTr, 'id': kId,
  'ms': kMs, 'sw': kSw, 'ur': kUr, 'fa': kFa, 'hi': kHi, 'bn': kBn, 'ru': kRu, 'zh': kZh, 'ja': kJa,
};

const kRtlUi = {'ar', 'ur', 'fa'};

/// لغة الهاتف إن كانت من لغات التطبيق، وإلا الإنجليزية.
String phoneLang() {
  for (final l in PlatformDispatcher.instance.locales) {
    final c = l.languageCode.toLowerCase();
    if (kTables.containsKey(c)) return c;
    if (c == 'in') return 'id'; // رمز قديم للإندونيسية
  }
  return 'en';
}

class I18n {
  static String ui = 'ar';

  static void apply(AppSettings s) {
    ui = s.uiLang == 'auto' ? phoneLang() : s.uiLang;
    if (!kTables.containsKey(ui)) ui = 'en';
  }

  static bool get rtl => kRtlUi.contains(ui);

  /// الاتجاه الأول عند أول فتح، حسب لغة الهاتف:
  /// هاتف عربي: من الإنجليزية إلى العربية؛ هاتف إنجليزي: من العربية إلى الإنجليزية؛
  /// وأي لغة أخرى: من العربية إلى لغة الهاتف.
  static (String, String) defaultPair() {
    final p = phoneLang();
    if (p == 'ar') return ('en', 'ar');
    if (p == 'en') return ('ar', 'en');
    if (sourceLangs.any((l) => l.code == p)) return ('ar', p);
    return ('ar', 'en');
  }
}

/// نص الواجهة بلغة المستخدم، مع ملء {n} و{lang} وغيرها.
String t(String key, [Map<String, Object> args = const {}]) {
  var s = kTables[I18n.ui]?[key] ?? kEn[key] ?? kAr[key] ?? key;
  args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// اسم اللغة كما يناسب واجهة المستخدم.
String langLabel(SourceLang l) => I18n.ui == 'ar' ? l.nameAr : l.native;
