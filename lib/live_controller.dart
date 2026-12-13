import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'cloud.dart';
import 'demo.dart';
import 'i18n.dart';
import 'models.dart';
import 'pro.dart';
import 'quran.dart';
import 'recognizers.dart';
import 'settings.dart';
import 'translator.dart';

/// يدير المحاضرة الجارية: يستمع، ويقطّع الكلام إلى جمل،
/// ويترجم الجملة الجارية لحظةً بلحظة، ويحفظ كل شيء.
class LiveController extends ChangeNotifier {
  final AppSettings settings;
  late final Translator _tr = Translator(settings);
  Recognizer? _rec;
  Session? session;

  /// الجملة التي يقولها المحاضر الآن (لم تكتمل بعد).
  String pendingSrc = '';

  /// ترجمتها العربية المؤقتة، تتحدّث أثناء الكلام.
  String pendingAr = '';

  String? error;
  bool running = false;

  /// انقطع الإنترنت فانتقلت الترجمة إلى محرّك الهاتف؛ ترجع وحدها حين يعود.
  bool offline = false;
  Timer? _back;

  /// مستوى صوت المتكلم الآن (0..1)، لكرة الصوت والتوهّج حول الشاشة.
  final level = ValueNotifier<double>(0);

  /// هل يُحسب وقت هذه المحاضرة من الساعة المجانية للمحرّك الأقوى؟
  bool _metered = false;

  /// إيقاف مؤقت: يتجاهل الكلام حتى يُستأنف (والتسجيل الصوتي مستمر).
  bool paused = false;
  bool get recordsAudio => _rec?.records ?? false;

  final _watch = Stopwatch();
  Timer? _tick;
  Timer? _silence;
  Timer? _liveTr;
  int? _segStart;
  int _liveReq = 0;

  /// ما سبق حفظه من النص الذي يعيده المحرّك في الجلسة الحالية.
  String _committed = '';
  Future<void> _queue = Future.value(); // لتبقى الترجمات بالترتيب

  LiveController(this.settings);

  int get elapsedMs => _watch.elapsedMilliseconds;

  Future<void> start() async {
    error = null;
    // المحرّك الأقوى: إن كان مسموحًا عند البدء يكمل حتى نهاية المحاضرة
    Pro.I.lectureGrace = Pro.I.canUse;
    _metered = settings.metered && Pro.I.lectureGrace && !Pro.I.subscribed;
    if (settings.quranDetect) unawaited(Quran.I.load().catchError((_) {})); // يُحمَّل في الخلفية
    final now = DateTime.now();
    final s = Session(
      id: now.millisecondsSinceEpoch.toString(),
      title: t('lectureTitle', {'date': fmtDate(now)}),
      created: now,
      sourceLang: settings.lang.code,
      targetLang: settings.target.code,
    );
    session = s;
    if (isDemo) {
      running = true;
      _watch
        ..reset()
        ..start();
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => notifyListeners());
      notifyListeners();
      _runDemo();
      return;
    }
    kDenoise = settings.denoise;
    final rec = await _pickRecognizer();
    _wire(rec);
    running = true;
    _watch
      ..reset()
      ..start();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_metered && !paused) Pro.I.addUsage(1000);
      notifyListeners();
    });
    if (settings.keepScreenOn) WakelockPlus.enable(); // تبقى الشاشة مضيئة
    notifyListeners();
    final path = settings.recordAudio
        ? await Store.audioPath(s.id, ext: rec is DeepgramRecognizer ? 'wav' : 'm4a')
        : null;
    await rec.start(audioPath: path);
    await Store.save(s);
  }

  void _wire(Recognizer rec) {
    rec.onPartial = _onPartial;
    rec.onFinal = _onFinal;
    rec.onError = (m) {
      error = m;
      notifyListeners();
    };
    rec.onLevel = (v) => level.value = paused ? 0 : v;
    rec.onLost = _goOffline;
    _rec = rec;
  }

  /// انقطع الإنترنت: نكمل بمحرّك الهاتف حتى لا تتوقف الترجمة، ونفحص عودته كل 15 ثانية.
  Future<void> _goOffline() async {
    if (offline || !running) return;
    offline = true;
    notifyListeners();
    _flushPending();
    try {
      await _rec?.stop();
    } catch (_) {}
    _committed = '';
    final dev = DeviceRecognizer(settings.lang);
    _wire(dev);
    await dev.start();
    _back?.cancel();
    _back = Timer.periodic(const Duration(seconds: 15), (_) => _tryOnline());
  }

  bool _switching = false;
  Future<void> _tryOnline() async {
    if (!offline || !running || _switching) return;
    _switching = true;
    try {
      final key = settings.deepgramKey.trim();
      final tk = key.isNotEmpty ? key : await Cloud.deepgramToken();
      if (tk == null || !running) return;
      _back?.cancel();
      _flushPending();
      try {
        await _rec?.stop();
      } catch (_) {}
      _committed = '';
      final rec = await _pickRecognizer();
      _wire(rec);
      await rec.start();
      offline = rec is! DeepgramRecognizer;
      if (offline) _back = Timer.periodic(const Duration(seconds: 15), (_) => _tryOnline());
      notifyListeners();
    } finally {
      _switching = false;
    }
  }

  /// المحرّك القوي إن أمكن، وإلا محرّك الهاتف (مثلًا بلا إنترنت).
  Future<Recognizer> _pickRecognizer() async {
    if (!settings.usesDeepgram) return DeviceRecognizer(settings.lang);
    final key = settings.deepgramKey.trim();
    Future<String?> auth() async {
      if (key.isNotEmpty) return 'Token $key';
      final tk = await Cloud.deepgramToken();
      return tk == null ? null : 'Bearer $tk';
    }

    if (await auth() == null) return DeviceRecognizer(settings.lang);
    return DeepgramRecognizer(settings.lang, auth);
  }

  /// عرض للتصوير: الجمل تُقال كلمةً كلمة وتظهر ترجمتها.
  Future<void> _runDemo() async {
    final src = demoSentences(settings.lang.code), dst = demoSentences(settings.target.code);
    final fast = kDemo == 'live';
    if (!fast) {
      // الفيديو: نخبر سكربت التصوير ليبدأ التسجيل، ثم ننتظر قليلًا قبل الكلام
      await demoMark('ready');
      await Future.delayed(const Duration(seconds: 6));
    }
    for (var i = 0; i < src.length && running; i++) {
      final words = src[i].split(' ');
      final tw = dst[i].split(' ');
      _segStart = elapsedMs;
      for (var w = 1; w <= words.length && running; w++) {
        pendingSrc = words.take(w).join(' ');
        final k = (tw.length * w / words.length).ceil();
        pendingAr = w < 3 ? '' : tw.take(k).join(' ');
        level.value = 0.35 + 0.6 * ((w * 7919) % 10) / 10;
        notifyListeners();
        await Future.delayed(Duration(milliseconds: fast ? 30 : 290));
      }
      final seg = Segment(t: _segStart ?? 0, src: src[i], ar: dst[i]);
      _segStart = null;
      pendingSrc = '';
      pendingAr = '';
      session?.segments.add(seg);
      notifyListeners();
      // في صورة الصفحة المباشرة تبقى الجملة الأخيرة «تُقال الآن»
      if (fast && i == src.length - 2) {
        final last = src.last.split(' ');
        pendingSrc = last.take((last.length * 0.7).ceil()).join(' ');
        final tl = dst.last.split(' ');
        pendingAr = tl.take((tl.length * 0.7).ceil()).join(' ');
        notifyListeners();
        await Future.delayed(const Duration(seconds: 3));
        await demoMark('shown');
        return;
      }
      await Future.delayed(Duration(milliseconds: fast ? 30 : 700));
    }
  }

  // ───────── تقطيع الكلام إلى جمل ─────────

  /// النص الذي لم يُحفظ بعد من نص المحرّك الحالي.
  String _rest(String t) {
    if (_committed.isEmpty) return t.trim();
    if (t.startsWith(_committed)) return t.substring(_committed.length).trim();
    // المحرّك بدأ جملة جديدة من الصفر، أو عدّل كلمات سابقة
    if (t.length < _committed.length * 0.6) {
      _committed = '';
      return t.trim();
    }
    return t.length > _committed.length
        ? t.substring(_committed.length).trim()
        : '';
  }

  static final _sentenceEnd = RegExp(r'[.?!؟。۔！？]+(?=\s|$)');

  void togglePause() {
    paused = !paused;
    if (paused) {
      level.value = 0;
      _flushPending();
      _watch.stop();
    } else {
      _committed = '';
      _ignoreUntilReset = true;
      _watch.start();
    }
    notifyListeners();
  }

  /// بعد الاستئناف: نتجاهل ما قيل أثناء الإيقاف ونبدأ مما يأتي بعده.
  bool _ignoreUntilReset = false;
  String _ignoredText = '';

  bool _skip(String t) {
    if (paused) {
      _ignoredText = t;
      return true;
    }
    if (_ignoreUntilReset) {
      if (_ignoredText.isNotEmpty && t.startsWith(_ignoredText)) {
        _committed = _ignoredText;
      }
      _ignoreUntilReset = false;
      _ignoredText = '';
    }
    return false;
  }

  void _onPartial(String t) {
    if (_skip(t)) return;
    var rest = _rest(t);
    // الجمل المكتملة (المنتهية بنقطة أو علامة استفهام) تُحفظ فورًا
    final ends = _sentenceEnd.allMatches(rest).toList();
    if (ends.isNotEmpty) {
      final cut = ends.last.end;
      final done = rest.substring(0, cut);
      for (final part in _splitSentences(done)) {
        _commit(part);
      }
      _committed = _prefixUpTo(t, done);
      rest = rest.substring(cut).trim();
    }
    _setPending(rest);
  }

  void _onFinal(String t) {
    if (paused) {
      _ignoredText = '';
      return;
    }
    if (_skip(t)) return;
    final rest = _rest(t);
    for (final part in _splitSentences(rest)) {
      _commit(part);
    }
    _committed = '';
    _setPending('');
  }

  /// يعيد بداية النص t حتى نهاية الجزء done.
  String _prefixUpTo(String t, String done) {
    final i = t.indexOf(done, (_committed.length - 5).clamp(0, t.length));
    if (i < 0) return t;
    return t.substring(0, i + done.length);
  }

  List<String> _splitSentences(String text) {
    final out = <String>[];
    var start = 0;
    for (final m in _sentenceEnd.allMatches(text)) {
      final s = text.substring(start, m.end).trim();
      if (s.isNotEmpty) out.add(s);
      start = m.end;
    }
    final tail = text.substring(start).trim();
    if (tail.isNotEmpty) out.add(tail);
    // اجمع الجمل القصيرة جدًا مع ما قبلها (مثل: «Yes.»)
    final merged = <String>[];
    for (final s in out) {
      if (merged.isNotEmpty && s.split(' ').length < 3) {
        merged[merged.length - 1] = '${merged.last} $s';
      } else {
        merged.add(s);
      }
    }
    return merged;
  }

  void _setPending(String rest) {
    _silence?.cancel();
    if (rest != pendingSrc) {
      if (pendingSrc.isEmpty && rest.isNotEmpty) _segStart ??= elapsedMs;
      pendingSrc = rest;
      _scheduleLiveTranslation();
      notifyListeners();
    }
    if (rest.isEmpty) {
      pendingAr = '';
      return;
    }
    // إذا سكت المحاضر لحظة، أو طالت الجملة كثيرًا، تُحفظ كما هي
    if (rest.split(' ').length > 40) {
      _flushPending();
    } else {
      _silence = Timer(const Duration(milliseconds: 1600), _flushPending);
    }
  }

  void _flushPending() {
    final p = pendingSrc.trim();
    if (p.isEmpty) return;
    _commit(p);
    _committed = '$_committed $p'.trim();
    // إذا كان المحرّك يعيد النص كاملًا، نتأكد أن البداية تطابق
    pendingSrc = '';
    pendingAr = '';
    notifyListeners();
  }

  void _scheduleLiveTranslation() {
    _liveTr?.cancel();
    final text = pendingSrc;
    if (text.isEmpty) return;
    _liveTr = Timer(const Duration(milliseconds: 450), () async {
      final req = ++_liveReq;
      try {
        final ar = await _tr.translateQuick(text);
        if (req == _liveReq && pendingSrc == text) {
          pendingAr = ar;
          notifyListeners();
        }
      } catch (_) {}
    });
  }

  void _commit(String text) {
    final s = session;
    if (s == null || text.trim().isEmpty) return;
    final seg = Segment(t: _segStart ?? elapsedMs, src: text.trim());
    // الترجمة المؤقتة تظهر فورًا حتى تصل الترجمة الدقيقة
    if (pendingSrc.trim() == seg.src && pendingAr.isNotEmpty) seg.ar = pendingAr;
    _segStart = null;
    _liveReq++;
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
        seg.ar = await _tr.translate(seg.src, prev);
      } catch (_) {
        if (seg.ar.isEmpty) seg.ar = '…';
      }
      _findVerse(s, seg);
      notifyListeners();
      await Store.save(s);
    });
  }

  void _findVerse(Session s, Segment seg) {
    if (!settings.quranDetect) return;
    final hit = findVerseAt(s, s.segments.indexOf(seg));
    if (hit != null) seg.q = [hit.lo, hit.hi];
  }

  Future<Session?> stop() async {
    _back?.cancel();
    offline = false;
    if (!running) return session;
    running = false;
    _tick?.cancel();
    _silence?.cancel();
    _liveTr?.cancel();
    _watch.stop();
    notifyListeners();
    await _rec?.stop();
    level.value = 0;
    _flushPending();
    await _queue;
    Pro.I.lectureGrace = false;
    await Pro.I.flush();
    final s = session;
    if (s != null) {
      s.durationMs = elapsedMs;
      s.hasAudio = await Store.audioFile(s.id) != null;
      await Store.save(s);
    }
    WakelockPlus.disable();
    notifyListeners();
    return s;
  }

  @override
  void dispose() {
    _tick?.cancel();
    _back?.cancel();
    _silence?.cancel();
    _liveTr?.cancel();
    _tr.dispose();
    Pro.I.lectureGrace = false;
    WakelockPlus.disable();
    super.dispose();
  }
}
