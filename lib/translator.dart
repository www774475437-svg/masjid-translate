import 'dart:convert';

import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:http/http.dart' as http;

import 'settings.dart';

/// يترجم كل جملة إلى العربية.
/// إن وُضع مفتاح Gemini تكون الترجمة أدق وتفهم سياق الدرس الشرعي،
/// وإلا تُستعمل ترجمة جوجل على الجهاز (مجانية وتعمل بلا إنترنت).
class Translator {
  final AppSettings settings;
  OnDeviceTranslator? _ml;

  Translator(this.settings);

  static Future<bool> isModelReady(SourceLang l) async {
    final m = OnDeviceTranslatorModelManager();
    return await m.isModelDownloaded(TranslateLanguage.arabic.bcpCode) &&
        (l.mlkit == TranslateLanguage.english ||
            await m.isModelDownloaded(l.mlkit.bcpCode));
  }

  static Future<void> downloadModels(SourceLang l) async {
    final m = OnDeviceTranslatorModelManager();
    await m.downloadModel(TranslateLanguage.arabic.bcpCode,
        isWifiRequired: false);
    if (l.mlkit != TranslateLanguage.english) {
      await m.downloadModel(l.mlkit.bcpCode, isWifiRequired: false);
    }
  }

  /// ترجمة سريعة للجملة وهي تُقال (على الجهاز، بلا انتظار الإنترنت).
  Future<String> translateQuick(String text) async {
    if (text.trim().isEmpty) return '';
    _ml ??= OnDeviceTranslator(
      sourceLanguage: settings.lang.mlkit,
      targetLanguage: TranslateLanguage.arabic,
    );
    return _ml!.translateText(text);
  }

  Future<String> translate(String text, List<String> previous) async {
    if (text.trim().isEmpty) return '';
    if (settings.geminiKey.isNotEmpty) {
      try {
        return await _gemini(text, previous);
      } catch (_) {
        // عند أي خلل نرجع إلى ترجمة الجهاز
      }
    }
    _ml ??= OnDeviceTranslator(
      sourceLanguage: settings.lang.mlkit,
      targetLanguage: TranslateLanguage.arabic,
    );
    return _ml!.translateText(text);
  }

  Future<String> _gemini(String text, List<String> previous) async {
    final ctx = previous.isEmpty
        ? ''
        : 'Previous sentences (context only, do NOT translate them):\n${previous.join('\n')}\n\n';
    final prompt =
        'You are a professional interpreter translating a live Islamic lecture/khutbah '
        'in a mosque from ${settings.lang.englishName} into clear Modern Standard Arabic. '
        'The text comes from speech recognition and may contain small recognition errors; '
        'fix obvious ones from context. Use the correct Arabic Islamic terms '
        '(e.g. "the Prophet" -> النبي ﷺ, "Allah" -> الله, "Quran" -> القرآن, '
        '"Companions" -> الصحابة رضي الله عنهم). If a Quran verse or a well-known hadith is '
        'quoted, write its original Arabic wording if you are certain of it. '
        'Return ONLY the Arabic translation of the sentence, nothing else.\n\n'
        '${ctx}Sentence:\n$text';
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=${settings.geminiKey}');
    final res = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.2,
                'thinkingConfig': {'thinkingBudget': 0},
              },
            }))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('gemini ${res.statusCode}');
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    final out = (j['candidates'][0]['content']['parts'][0]['text'] as String)
        .trim();
    if (out.isEmpty) throw Exception('empty');
    return out;
  }

  void dispose() {
    _ml?.close();
  }
}
