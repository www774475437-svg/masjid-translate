import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// جملة واحدة من المحاضرة: وقتها من بداية التسجيل، والأصل، والترجمة.
class Segment {
  int t; // بالملّي ثانية من بداية المحاضرة
  String src;
  String ar;
  bool marked;

  /// الآية (أو الآيات المتتالية) التي قرأها المتكلّم في هذه الجملة: [أولها، آخرها]
  /// بالترقيم الكلّي للمصحف (0 إلى 6235)، أو null إن لم تكن آية.
  List<int>? q;

  Segment({required this.t, required this.src, this.ar = '', this.marked = false, this.q});

  Map<String, dynamic> toJson() => {'t': t, 'src': src, 'ar': ar, if (marked) 'm': true, if (q != null) 'q': q};

  factory Segment.fromJson(Map<String, dynamic> j) => Segment(
        t: (j['t'] ?? 0) as int,
        src: (j['src'] ?? j['en'] ?? '') as String,
        ar: (j['ar'] ?? '') as String,
        marked: (j['m'] ?? false) as bool,
        q: j['q'] is List && (j['q'] as List).length == 2 ? List<int>.from(j['q'] as List) : null,
      );
}

class Session {
  final String id;
  String title;
  final DateTime created;
  int durationMs;
  final String sourceLang; // رمز لغة المحاضر، مثل en
  final String targetLang; // لغة الترجمة، مثل ar
  bool hasAudio;
  final List<Segment> segments;

  /// معلومات يضيفها المستخدم بعد المحاضرة، ليتذكرها بعد سنين.
  String sheikh;
  String mosque;
  String notes;
  String place; // وصف المكان أو العنوان
  double? lat, lng;
  String summary; // ملخّص الخطبة بالذكاء الاصطناعي
  Map<int, String> sections; // رقم أول جملة في الفقرة ← عنوانها

  Session({
    required this.id,
    required this.title,
    required this.created,
    required this.sourceLang,
    this.targetLang = 'ar',
    this.durationMs = 0,
    this.hasAudio = false,
    List<Segment>? segments,
    this.sheikh = '',
    this.mosque = '',
    this.notes = '',
    this.place = '',
    this.lat,
    this.lng,
    this.summary = '',
    Map<int, String>? sections,
  })  : segments = segments ?? [],
        sections = sections ?? {};

  bool get hasInfo => sheikh.isNotEmpty || mosque.isNotEmpty || notes.isNotEmpty || place.isNotEmpty || lat != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'created': created.toIso8601String(),
        'durationMs': durationMs,
        'sourceLang': sourceLang,
        'targetLang': targetLang,
        'hasAudio': hasAudio,
        'segments': segments.map((s) => s.toJson()).toList(),
        if (sheikh.isNotEmpty) 'sheikh': sheikh,
        if (mosque.isNotEmpty) 'mosque': mosque,
        if (notes.isNotEmpty) 'notes': notes,
        if (place.isNotEmpty) 'place': place,
        if (lat != null) 'lat': lat,
        if (lng != null) 'lng': lng,
        if (summary.isNotEmpty) 'summary': summary,
        if (sections.isNotEmpty) 'sections': {for (final e in sections.entries) '${e.key}': e.value},
      };

  factory Session.fromJson(Map<String, dynamic> j) => Session(
        id: j['id'] as String,
        title: (j['title'] ?? '') as String,
        created: DateTime.tryParse(j['created'] ?? '') ?? DateTime.now(),
        durationMs: (j['durationMs'] ?? 0) as int,
        sourceLang: (j['sourceLang'] ?? 'en') as String,
        targetLang: (j['targetLang'] ?? 'ar') as String,
        hasAudio: (j['hasAudio'] ?? false) as bool,
        segments: ((j['segments'] ?? []) as List)
            .map((e) => Segment.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        sheikh: (j['sheikh'] ?? '') as String,
        mosque: (j['mosque'] ?? '') as String,
        notes: (j['notes'] ?? '') as String,
        place: (j['place'] ?? '') as String,
        lat: (j['lat'] as num?)?.toDouble(),
        lng: (j['lng'] as num?)?.toDouble(),
        summary: (j['summary'] ?? '') as String,
        sections: {
          for (final e in ((j['sections'] ?? {}) as Map).entries)
            if (int.tryParse('${e.key}') != null) int.parse('${e.key}'): '${e.value}'
        },
      );
}

/// حفظ المحاضرات على الجهاز فقط (لا شيء يُرفع إلى أي مكان).
class Store {
  static Future<Directory> _root() async {
    final docs = await getApplicationDocumentsDirectory();
    final d = Directory('${docs.path}/sessions');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<Directory> dirOf(String id) async {
    final r = await _root();
    final d = Directory('${r.path}/$id');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  static Future<String> audioPath(String id, {String ext = 'wav'}) async =>
      '${(await dirOf(id)).path}/audio.$ext';

  /// ملف صوت المحاضرة إن وُجد (wav من Deepgram أو m4a من محرّك الهاتف).
  static Future<File?> audioFile(String id) async {
    final d = await dirOf(id);
    for (final ext in ['m4a', 'wav']) {
      final f = File('${d.path}/audio.$ext');
      if (await f.exists() && await f.length() > 4096) return f;
    }
    return null;
  }

  static Future<void> save(Session s) async {
    final d = await dirOf(s.id);
    await File('${d.path}/session.json').writeAsString(jsonEncode(s.toJson()));
  }

  static Future<List<Session>> list() async {
    final r = await _root();
    final out = <Session>[];
    await for (final e in r.list()) {
      if (e is Directory) {
        final f = File('${e.path}/session.json');
        if (await f.exists()) {
          try {
            out.add(Session.fromJson(jsonDecode(await f.readAsString())));
          } catch (_) {}
        }
      }
    }
    out.sort((a, b) => b.created.compareTo(a.created));
    return out;
  }

  static Future<void> delete(String id) async {
    final d = await dirOf(id);
    if (await d.exists()) await d.delete(recursive: true);
  }
}

String fmtDuration(int ms) {
  final s = ms ~/ 1000;
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

String fmtDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)} - ${two(d.hour)}:${two(d.minute)}';
}
