import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'models.dart';
import 'recognizers.dart';
import 'settings.dart';
import 'translator.dart';

/// يدير المحاضرة الجارية: الاستماع، التقطيع إلى جمل، الترجمة، والحفظ.
class LiveController extends ChangeNotifier {
  final AppSettings settings;
  late final Translator _tr = Translator(settings);
  Recognizer? _rec;
  Session? session;
  String partial = '';
  String? error;
  bool running = false;
  bool get recordsAudio => _rec?.records ?? false;

  final _watch = Stopwatch();
  Timer? _tick;
  int? _segStart;
  Future<void> _queue = Future.value(); // لتبقى الترجمات بالترتيب

  LiveController(this.settings);

  int get elapsedMs => _watch.elapsedMilliseconds;

  Future<void> start() async {
    error = null;
    final now = DateTime.now();
    final s = Session(
      id: now.millisecondsSinceEpoch.toString(),
      title: 'محاضرة ${fmtDate(now)}',
      created: now,
      sourceLang: settings.lang.code,
    );
    session = s;
    final rec = settings.usesDeepgram
        ? DeepgramRecognizer(settings.lang, settings.deepgramKey)
        : DeviceRecognizer(settings.lang);
    rec.onPartial = (t) {
      _segStart ??= elapsedMs;
      partial = t;
      notifyListeners();
    };
    rec.onFinal = _addSentence;
    rec.onError = (m) {
      error = m;
      notifyListeners();
    };
    _rec = rec;
    running = true;
    _watch
      ..reset()
      ..start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
    WakelockPlus.enable(); // تبقى الشاشة مضيئة طوال المحاضرة
    notifyListeners();
    await rec.start(audioPath: rec.records ? await Store.audioPath(s.id) : null);
    await Store.save(s);
  }

  void _addSentence(String text) {
    final s = session;
    if (s == null) return;
    final seg = Segment(t: _segStart ?? elapsedMs, src: text);
    _segStart = null;
    partial = '';
    s.segments.add(seg);
    notifyListeners();
    final prev = s.segments.length > 1
        ? s.segments
            .sublist((s.segments.length - 4).clamp(0, s.segments.length - 1),
                s.segments.length - 1)
            .map((e) => e.src)
            .toList()
        : <String>[];
    _queue = _queue.then((_) async {
      try {
        seg.ar = await _tr.translate(text, prev);
      } catch (_) {
        seg.ar = '…';
      }
      notifyListeners();
      await Store.save(s);
    });
  }

  Future<Session?> stop() async {
    if (!running) return session;
    running = false;
    _tick?.cancel();
    _watch.stop();
    notifyListeners();
    await _rec?.stop();
    if (partial.trim().isNotEmpty) _addSentence(partial.trim());
    await _queue;
    final s = session;
    if (s != null) {
      s.durationMs = elapsedMs;
      s.hasAudio = _rec?.records ?? false;
      await Store.save(s);
    }
    WakelockPlus.disable();
    notifyListeners();
    return s;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _tr.dispose();
    WakelockPlus.disable();
    super.dispose();
  }
}
