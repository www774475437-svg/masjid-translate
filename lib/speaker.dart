import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import 'cloud.dart';
import 'live_controller.dart';

/// قراءة الترجمة بصوت طبيعي من الذكاء الاصطناعي في السماعة، جملة بعد جملة.
/// التأخر بضع ثوانٍ مقبول؛ وإن تراكمت الجمل نتجاوز الأقدم حتى لا يبتعد الصوت عن الخطيب.
class Speaker {
  final LiveController c;
  Speaker(this.c);

  final _player = AudioPlayer();
  bool on = false;
  int _next = 0;
  bool _busy = false;
  int _file = 0;

  void start() {
    if (on) return;
    on = true;
    _next = c.session?.segments.length ?? 0; // من الجملة القادمة
    c.addListener(_pump);
  }

  Future<void> stop() async {
    if (!on) return;
    on = false;
    c.removeListener(_pump);
    try {
      await _player.stop();
    } catch (_) {}
  }

  Future<void> _pump() async {
    if (!on || _busy) return;
    final segs = c.session?.segments ?? const [];
    // تراكم أكثر من ثلاث جمل: نلحق بالخطيب
    if (segs.length - _next > 3) _next = segs.length - 2;
    if (_next >= segs.length) return;
    final text = segs[_next].ar.trim();
    // الترجمة تصل بعد الجملة بلحظة؛ ننتظرها ما لم تأتِ جملة بعدها
    if (text.isEmpty) {
      if (_next < segs.length - 1) _next++;
      return;
    }
    _busy = true;
    _next++;
    try {
      final r = await http
          .post(Uri.parse('$kCloudApi/tts'),
              headers: {'x-app': 'masjid-translate', 'content-type': 'application/json'}, body: jsonEncode({'text': text}))
          .timeout(const Duration(seconds: 25));
      if (r.statusCode == 200 && on) {
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/say_${_file++ % 4}.wav');
        await f.writeAsBytes(r.bodyBytes, flush: true);
        await _player.setFilePath(f.path);
        await _player.play();
        await _player.processingStateStream.firstWhere((s) => s == ProcessingState.completed).timeout(const Duration(seconds: 60));
      }
    } catch (_) {
      // أي خلل في الصوت لا يوقف الترجمة المكتوبة
    } finally {
      _busy = false;
      if (on) unawaited(_pump());
    }
  }

  void dispose() {
    stop();
    _player.dispose();
  }
}
