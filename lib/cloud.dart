import 'dart:convert';

import 'package:http/http.dart' as http;

/// خادم التطبيق على Cloudflare. مفاتيح Deepgram و Gemini محفوظة هناك،
/// فيعمل المحرّكان القويّان للجميع بلا مفتاح داخل التطبيق.
const kCloudApi = 'https://masjid-translate-api.www774475437.workers.dev';
const _headers = {'x-app': 'masjid-translate'};

class Cloud {
  /// مفتاح مؤقت من Deepgram لفتح اتصال الاستماع (يصلح نحو دقيقة).
  static Future<String?> deepgramToken() async {
    try {
      final r = await http.get(Uri.parse('$kCloudApi/dg-token'), headers: _headers).timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) return null;
      final t = (jsonDecode(r.body) as Map)['token'];
      return t is String && t.isNotEmpty ? t : null;
    } catch (_) {
      return null;
    }
  }

  /// ترجمة بـ Gemini عبر الخادم.
  static Future<String> gemini(String prompt) async {
    final r = await http
        .post(Uri.parse('$kCloudApi/translate'),
            headers: {..._headers, 'content-type': 'application/json'}, body: jsonEncode({'prompt': prompt}))
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('cloud ${r.statusCode}');
    final out = ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['text'] ?? '') as String;
    if (out.trim().isEmpty) throw Exception('empty');
    return out.trim();
  }
}
