import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'models.dart';

/// القرآن داخل التطبيق: النص العثماني، والترجمة الإنجليزية، والمختصر في التفسير،
/// وفهرس مقسّم مسبقًا يعرف به التطبيق الآية التي يقرؤها الخطيب، بلا إنترنت.
///
/// قواعد التقسيم هنا مطابقة لما في tool/quran/qnorm.py الذي بُني به الفهرس؛
/// إن غُيّرت هنا وجب تغييرها هناك ثم إعادة بناء الملفات.

// ───────── تقسيم الإنجليزية ─────────

const _enStopList = '''
a an the and or but if then so of to in on at by for from with without into onto upon about as than that this
these those there here which who whom whose what when where why how is are was were be been being am do does did
done have has had having will would shall should can could may might must not no nor it its it's he him his she
her hers they them their theirs we us our ours i me my mine you your yours ye thee thou thy thine unto hath doth
art shalt wilt hast dost indeed verily also only all any some such very own same other each every
just even yet up out over under again further once both few more most lest whoever whatever except
said say says saying let make made
''';
final Set<String> _enStop = _enStopList.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();

const _enMap = {'god': 'allah', 'gods': 'allah', 'deity': 'allah', 'deities': 'allah', 'allahs': 'allah', 'lords': 'lord'};

String enStem(String w) {
  if (w.length > 4 && w.endsWith('ies')) {
    w = '${w.substring(0, w.length - 3)}y';
  } else if (w.length > 5 && w.endsWith('ing')) {
    w = w.substring(0, w.length - 3);
  } else if (w.length > 5 && w.endsWith('eth')) {
    w = w.substring(0, w.length - 3);
  } else if (w.length > 4 && w.endsWith('ed')) {
    w = w.substring(0, w.length - 2);
  } else if (w.length > 4 && w.endsWith('es')) {
    w = w.substring(0, w.length - 2);
  } else if (w.length > 3 && w.endsWith('s') && !w.endsWith('ss')) {
    w = w.substring(0, w.length - 1);
  }
  if (w.length > 5 && w.endsWith('ly')) w = w.substring(0, w.length - 2);
  if (w.length > 5 && w.endsWith('er')) w = w.substring(0, w.length - 2);
  if (w.length > 4 && w.endsWith('e')) w = w.substring(0, w.length - 1);
  return w;
}

final _enSplit = RegExp(r'[^a-z]+');

List<String> enTokens(String text) {
  final t = text.toLowerCase().replaceAll('’', '').replaceAll("'", '');
  final out = <String>[];
  for (var w in t.split(_enSplit)) {
    if (w.isEmpty || _enStop.contains(w)) continue;
    w = _enMap[w] ?? w;
    if (w.length < 3) continue;
    out.add(enStem(w));
  }
  return out;
}

// ───────── تقسيم العربية ─────────

String arNormChars(String t) {
  final b = StringBuffer();
  for (final r in t.runes) {
    if ((r >= 0x064B && r <= 0x065F) || r == 0x0670 || (r >= 0x06D6 && r <= 0x06ED) || r == 0x0640) continue;
    var c = r;
    if (c == 0x0671 || c == 0x0623 || c == 0x0625 || c == 0x0622) {
      c = 0x0627; // ٱ أ إ آ ← ا
    } else if (c == 0x0649) {
      c = 0x064A; // ى ← ي
    } else if (c == 0x0629) {
      c = 0x0647; // ة ← ه
    } else if (c == 0x0624) {
      c = 0x0648; // ؤ ← و
    } else if (c == 0x0626) {
      c = 0x064A; // ئ ← ي
    }
    if (c < 0x0621 || c > 0x064A) c = 0x20;
    b.writeCharCode(c);
  }
  return b.toString();
}

const _arStopList = '''
من في على الى عن ان او ثم ما لا لم لن هو هي هم هن انا نحن انت انتم ذلك هذا هذه هؤلاء اولئك الذين الذي التي
اللاتي قد كان كانت كانوا يكون يا اذا اذ إن لو بل كل بعض حتى عند منه منهم فيه فيها عليه عليهم لهم له لكم انه انهم
ومن وما ولا وهو وهم فلا فما بما لما مما عما كما الا اي ايها
''';
final Set<String> _arStop =
    _arStopList.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map(arNormChars).toSet();
const _arPre = ['وال', 'فال', 'بال', 'كال', 'لل', 'ال'];
const _arAllah = {'الله', 'بالله', 'لله', 'والله', 'فالله', 'تالله', 'ولله', 'فلله', 'اللهم'};

String arStem(String w) {
  if (_arAllah.contains(w)) return 'الله';
  for (final p in _arPre) {
    if (w.startsWith(p) && w.length - p.length >= 2) return w.substring(p.length);
  }
  if (w.length >= 5 && (w.startsWith('و') || w.startsWith('ف'))) return w.substring(1);
  return w;
}

List<String> arTokens(String text) {
  final out = <String>[];
  for (var w in arNormChars(text).split(' ')) {
    if (w.isEmpty || _arStop.contains(w) || w.length < 2) continue;
    w = arStem(w);
    if (w.length < 2) continue;
    out.add(w);
  }
  return out;
}

// ───────── المطابقة ─────────

/// آية أو آيات متتالية (بالترقيم الكلّي من 0 إلى 6235).
class QuranHit {
  final int lo, hi;
  const QuranHit(this.lo, this.hi);
}

const _windows = [
  [0, 0], [0, 1], [-1, 0], [0, 2], [-1, 1], [-2, 0], //
];

class _Index {
  final Map<String, int> pos;
  final List<List<List<int>>> vs; // [نسخة][آية] = أرقام الكلمات
  final List<List<int>> post;
  final List<int> df;
  final List<double> idf;

  _Index(this.pos, this.vs, this.post, this.df, this.idf);

  static const maxDf = 400; // الكلمات الشائعة جدًا لا ترشّح آيات

  factory _Index.build(List words, List versions) {
    final vs = [
      for (final v in versions) [for (final a in v as List) List<int>.from(a as List)]
    ];
    final pos = <String, int>{for (var i = 0; i < words.length; i++) words[i] as String: i};
    final n = vs.first.length;
    final df = List<int>.filled(words.length, 0);
    final post = List.generate(words.length, (_) => <int>[]);
    for (var a = 0; a < n; a++) {
      final seen = <int>{};
      for (final v in vs) {
        seen.addAll(v[a]);
      }
      for (final w in seen) {
        df[w]++;
        post[w].add(a);
      }
    }
    final idf = [for (final d in df) math.log((n + 1) / (d + 0.5))];
    return _Index(pos, vs, post, df, idf);
  }

  /// يعيد [صالحة؟، الدرجة، نسبة ما قُرئ من الآية].
  (bool, double, double) _feat(List<int> q, Set<int> qset, double qw, List<int> at) {
    final aset = at.toSet();
    var hit = 0;
    var mw = 0.0;
    for (final w in qset) {
      if (aset.contains(w)) {
        hit++;
        mw += idf[w];
      }
    }
    var aw = 0.0;
    for (final w in aset) {
      aw += idf[w];
    }
    final pairs = <int>{};
    for (var i = 0; i + 1 < at.length; i++) {
      pairs.add(at[i] * 1000003 + at[i + 1]);
    }
    var big = 0;
    for (var i = 0; i + 1 < q.length; i++) {
      if (pairs.contains(q[i] * 1000003 + q[i + 1])) big++;
    }
    final covA = aw > 0 ? mw / aw : 0.0;
    final covQ = qw > 0 ? mw / qw : 0.0;
    final ok = big >= 2 &&
        ((hit >= 4 && covA >= 0.6 && covQ >= 0.45) ||
            (hit >= 3 && covA >= 0.8 && covQ >= 0.8) ||
            (hit >= 6 && covQ >= 0.8 && big >= 3) ||
            (hit >= 5 && covQ >= 0.9 && big >= 4) ||
            (hit >= 4 && covQ >= 0.95 && big >= 3));
    return (ok, 2 * covQ + covA + 0.05 * big, covA);
  }

  QuranHit? match(List<String> toks) {
    final q = <int>[for (final w in toks) if (pos.containsKey(w)) pos[w]!];
    final qset = q.toSet();
    if (qset.length < 3) return null;
    final score = <int, double>{};
    for (final w in qset) {
      if (df[w] > maxDf) continue;
      for (final a in post[w]) {
        score[a] = (score[a] ?? 0) + idf[w];
      }
    }
    if (score.isEmpty) return null;
    var qw = 0.0;
    for (final w in qset) {
      qw += idf[w];
    }
    final n = vs.first.length;
    final cands = score.keys.toList()..sort((x, y) => score[y]!.compareTo(score[x]!));
    final found = <(int, int), double>{};
    for (final a in cands.take(12)) {
      // الآية وحدها، أو مع ما حولها إلى ثلاث آيات (إذا قرأ الخطيب أكثر من آية)
      for (final wdw in _windows) {
        final lo = a + wdw[0], hi = a + wdw[1];
        if (lo < 0 || hi >= n) continue;
        double? best;
        for (final v in vs) {
          final at = <int>[for (var k = lo; k <= hi; k++) ...v[k]];
          final (ok, s, covA) = _feat(q, qset, qw, at);
          // عدة آيات معًا: يجب أن تكون مقروءة في أغلبها، لا كلمات متفرقة منها
          if (ok && hi > lo && covA < 0.5) continue;
          if (ok && (best == null || s > best)) best = s;
        }
        if (best != null && (lo == hi || best > (found[(a, a)] ?? 0) + 0.15)) {
          found[(lo, hi)] = best;
        }
      }
    }
    if (found.isEmpty) return null;
    final rank = found.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
    final top = rank.first;
    // إذا تقاربت آيتان مختلفتان (عبارة تتكرر في القرآن) فلا نجزم بواحدة
    for (final o in rank.skip(1)) {
      final overlap = !(o.key.$2 < top.key.$1 || o.key.$1 > top.key.$2);
      if (!overlap && o.value >= top.value - 0.08) return null;
    }
    return QuranHit(top.key.$1, top.key.$2);
  }
}

class _Data {
  final List<int> counts;
  final List<String> namesAr, namesEn, uth, en;
  final _Index enIx, arIx;
  _Data(this.counts, this.namesAr, this.namesEn, this.uth, this.en, this.enIx, this.arIx);
}

_Data _decode(Uint8List bytes) {
  final m = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
  return _Data(
    List<int>.from(m['counts'] as List),
    List<String>.from(m['names_ar'] as List),
    List<String>.from(m['names_en'] as List),
    List<String>.from(m['uth'] as List),
    List<String>.from(m['en'] as List),
    _Index.build(m['en_words'] as List, m['en_ix'] as List),
    _Index.build(m['ar_words'] as List, m['ar_ix'] as List),
  );
}

List<String> _decodeList(Uint8List bytes) =>
    List<String>.from(jsonDecode(utf8.decode(gzip.decode(bytes))) as List);

class Quran {
  Quran._();
  static final Quran I = Quran._();

  _Data? _d;
  Future<void>? _loading;
  final Map<String, List<String>> _tafsir = {};

  bool get ready => _d != null;

  Future<void> load() => _loading ??= () async {
        final b = await rootBundle.load('assets/quran/quran.json.gz');
        _d = await compute(_decode, b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
      }();

  /// السورة والآية لرقم كلّي.
  (int, int) sa(int g) {
    final c = _d!.counts;
    var s = 0;
    while (s < 113 && g >= c[s]) {
      g -= c[s];
      s++;
    }
    return (s + 1, g + 1);
  }

  String surahName(int s, {bool en = false}) => en ? _d!.namesEn[s - 1] : _d!.namesAr[s - 1];
  String uthmani(int g) => _d!.uth[g];
  String english(int g) => _d!.en[g];

  /// «سورة البقرة: ٢٥٥» أو «البقرة: ٢٥٥–٢٥٧»
  String refAr(int lo, int hi) {
    final (s, a) = sa(lo);
    final (_, b) = sa(hi);
    return 'سورة ${surahName(s)}: ${_arDigits(a)}${b != a ? '–${_arDigits(b)}' : ''}';
  }

  String refEn(int lo, int hi) {
    final (s, a) = sa(lo);
    final (_, b) = sa(hi);
    return 'Surah ${surahName(s, en: true)} $s:$a${b != a ? '–$b' : ''}';
  }

  /// يبحث عن آية في كلام المتكلّم بلغته (الإنجليزية أو العربية).
  QuranHit? match(String text, String lang) {
    final d = _d;
    if (d == null || text.trim().isEmpty) return null;
    if (lang == 'en') return d.enIx.match(enTokens(text));
    if (lang == 'ar') return d.arIx.match(arTokens(text));
    return null;
  }

  /// «المختصر في التفسير» للآية: 'ar' أو 'en'.
  Future<String> tafsir(int g, String lang) async {
    final l = lang == 'ar' ? 'ar' : 'en';
    if (!_tafsir.containsKey(l)) {
      final b = await rootBundle.load('assets/quran/tafsir_$l.json.gz');
      final List<String> list = await compute(_decodeList, b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes));
      _tafsir[l] = list;
    }
    final List<String> t = _tafsir[l]!;
    return g >= 0 && g < t.length ? t[g] : '';
  }
}

/// هل قرأ المتكلّم آية في الجملة رقم i؟ نبحث في كلامه بلغته، ثم في الترجمة العربية،
/// ثم في الجملة مع التي قبلها (إذا انقسمت الآية على جملتين).
QuranHit? findVerseAt(Session s, int i) {
  if (!Quran.I.ready || i < 0 || i >= s.segments.length) return null;
  final seg = s.segments[i];
  final src = s.sourceLang, dst = s.targetLang;
  var hit = Quran.I.match(seg.src, src);
  if (hit == null && dst == 'ar' && seg.ar.length > 6) hit = Quran.I.match(seg.ar, 'ar');
  if (hit == null && i > 0 && s.segments[i - 1].q == null) {
    final p = s.segments[i - 1];
    hit = Quran.I.match('${p.src} ${seg.src}', src);
    if (hit == null && dst == 'ar') hit = Quran.I.match('${p.ar} ${seg.ar}', 'ar');
  }
  return hit;
}

String _arDigits(int n) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return n.toString().split('').map((c) => d[int.parse(c)]).join();
}
