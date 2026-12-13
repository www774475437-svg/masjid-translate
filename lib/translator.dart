import 'dart:convert';

import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:http/http.dart' as http;

import 'cloud.dart';
import 'settings.dart';

/// يترجم كل جملة إلى العربية.
/// إن وُضع مفتاح Gemini تكون الترجمة أدق وتفهم سياق الدرس الشرعي،
/// وإلا تُستعمل ترجمة جوجل على الجهاز (مجانية وتعمل بلا إنترنت).
class Translator {
  final AppSettings settings;
  OnDeviceTranslator? _ml;

  Translator(this.settings);

  /// ملفات الترجمة على الجهاز: لغة المحاضر ولغة الترجمة (الإنجليزية مضمّنة دائمًا).
  static Future<bool> isModelReady(SourceLang src, SourceLang dst) async {
    final m = OnDeviceTranslatorModelManager();
    for (final l in [src, dst]) {
      if (l.mlkit == TranslateLanguage.english) continue;
      if (!await m.isModelDownloaded(l.mlkit.bcpCode)) return false;
    }
    return true;
  }

  static Future<void> downloadModels(SourceLang src, SourceLang dst) async {
    final m = OnDeviceTranslatorModelManager();
    for (final l in [src, dst]) {
      if (l.mlkit == TranslateLanguage.english) continue;
      await m.downloadModel(l.mlkit.bcpCode, isWifiRequired: false);
    }
  }

  OnDeviceTranslator get _device => _ml ??= OnDeviceTranslator(
        sourceLanguage: settings.lang.mlkit,
        targetLanguage: settings.target.mlkit,
      );

  /// ترجمة سريعة للجملة وهي تُقال (على الجهاز، بلا انتظار الإنترنت).
  Future<String> translateQuick(String text) async {
    if (text.trim().isEmpty) return '';
    return _device.translateText(text);
  }

  Future<String> translate(String text, List<String> previous) async {
    if (text.trim().isEmpty) return '';
    if (settings.usesGemini) {
      try {
        return await _gemini(text, previous);
      } catch (_) {
        // عند أي خلل (مثل انقطاع الإنترنت) نرجع إلى ترجمة الجهاز
      }
    }
    return _device.translateText(text);
  }

  Future<String> _gemini(String text, List<String> previous) async {
    final ctx = previous.isEmpty
        ? ''
        : 'Previous sentences (context only, do NOT translate them):\n${previous.join('\n')}\n\n';
    final to = settings.target;
    final arabic = to.code == 'ar';
    final prompt =
        'You are a professional interpreter translating a live Islamic lecture/khutbah '
        'in a mosque from ${settings.lang.englishName} into clear, natural ${arabic ? 'Modern Standard Arabic' : to.englishName}. '
        'The text comes from speech recognition in a noisy, echoing mosque: words may be misheard, cut off or missing. '
        'Understand what the speaker most plausibly said from the context and the topic, and translate that meaning; '
        'never output gibberish and never add ideas the speaker did not say. Use the correct Islamic terms'
        '${arabic ? ' (e.g. "the Prophet" -> النبي ﷺ, "Allah" -> الله, "Quran" -> القرآن, "Companions" -> الصحابة رضي الله عنهم)' : ''}. '
        'If a Quran verse or a well-known hadith is quoted, '
        '${arabic ? 'write its original Arabic wording if you are certain of it' : 'translate its meaning faithfully'}. '
        'Return ONLY the ${to.englishName} translation of the sentence, nothing else.\n\n'
        '${ctx}Sentence:\n$text';
    // بلا مفتاح شخصي: عبر خادم التطبيق الذي يحفظ المفتاح
    if (settings.geminiKey.trim().isEmpty) return Cloud.gemini(prompt);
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
