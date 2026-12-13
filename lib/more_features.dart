import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'cloud.dart';
import 'i18n.dart';
import 'kit.dart';
import 'lecture_extras.dart';
import 'models.dart';
import 'paywall.dart';
import 'pro.dart';
import 'settings.dart';
import 'translator.dart';

// ═══════════════ مشاركة جملة كصورة ═══════════════

/// بطاقة أنيقة فيها الجملة وترجمتها واسم الشيخ والمسجد، تُشارك كصورة.
Future<void> shareQuoteImage(BuildContext context, Session s, Segment e) async {
  final key = GlobalKey();
  final tgtRtl = langOf(s.targetLang).rtl, srcRtl = langOf(s.sourceLang).rtl;
  final who = [if (s.sheikh.isNotEmpty) s.sheikh, if (s.mosque.isNotEmpty) s.mosque].join(' • ');
  await showDialog<void>(
    context: context,
    builder: (ctx) => Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          RepaintBoundary(
            key: key,
            child: Container(
              width: 340,
              padding: const EdgeInsets.fromLTRB(26, 30, 26, 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: const LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF16305E), Color(0xFF0B1A36)]),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Icon(CupertinoIcons.text_quote, color: Color(0xFF8AB4FF), size: 30),
                const SizedBox(height: 14),
                Text(e.ar,
                    textDirection: tgtRtl ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                        fontFamily: fontFor(e.ar), color: Colors.white, fontSize: 22, height: 1.7, fontWeight: FontWeight.w800)),
                if (e.src.trim().isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(height: 1, color: Colors.white12),
                  const SizedBox(height: 12),
                  Text(e.src,
                      textDirection: srcRtl ? TextDirection.rtl : TextDirection.ltr,
                      style: TextStyle(fontFamily: fontFor(e.src), color: Colors.white70, fontSize: 14.5, height: 1.6)),
                ],
                const SizedBox(height: 20),
                Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/icon.png', width: 30, height: 30)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (who.isNotEmpty)
                        Text(who,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
                      Text(t('appName'), style: const TextStyle(color: Colors.white54, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 340,
            child: SoftButton(
              label: t('shareImage'),
              icon: CupertinoIcons.square_arrow_up,
              soft: true,
              onTap: () async {
                try {
                  final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
                  final img = await b.toImage(pixelRatio: 3);
                  final data = await img.toByteData(format: ui.ImageByteFormat.png);
                  final f = File('${(await getTemporaryDirectory()).path}/quote.png');
                  await f.writeAsBytes(data!.buffer.asUint8List());
                  await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')]);
                } catch (_) {}
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ),
        ]),
      ),
    ),
  );
}

// ═══════════════ بطاقات تنبيه بشكل الآيفون ═══════════════

Future<bool> iosConfirm(BuildContext context, {required String title, required String body, required String yes, required String no}) async =>
    (await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Padding(padding: const EdgeInsets.only(top: 8), child: Text(body, style: const TextStyle(height: 1.5))),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.pop(ctx, false), child: Text(no)),
          CupertinoDialogAction(isDefaultAction: true, onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
        ],
      ),
    )) ??
    false;

/// اختيار تنقية الصوت، مع تحذير قبل تفعيل القوية.
Future<void> chooseDenoise(BuildContext context, AppSettings st) async {
  final v = await showGlassActions(context, title: t('denoise'), items: [
    GlassAction('auto', CupertinoIcons.wand_rays, t('denoiseAuto')),
    GlassAction('strong', CupertinoIcons.waveform_path_badge_minus, t('denoiseStrong')),
    GlassAction('off', CupertinoIcons.nosign, t('denoiseOff')),
  ]);
  if (v == null || !context.mounted) return;
  if (v == 'strong') {
    final ok = await iosConfirm(context, title: t('denoiseStrong'), body: t('denoiseWarn'), yes: t('enable'), no: t('denoiseBack'));
    st.denoise = ok ? 'strong' : 'auto';
  } else {
    st.denoise = v;
  }
  await st.save();
}

// ═══════════════ تذكير الجمعة ═══════════════

class FridayReminder {
  static final _n = FlutterLocalNotificationsPlugin();
  static const _id = 7072;

  static Future<bool> apply(AppSettings st) async {
    try {
      await _n.initialize(const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ));
      await _n.cancel(_id);
      if (!st.fridayReminder) return true;
      if (Platform.isIOS) {
        final ok = await _n
            .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, sound: true);
        if (ok != true) return false;
      } else {
        await _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      }
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation(await FlutterTimezone.getLocalTimezone()));
      final now = tz.TZDateTime.now(tz.local);
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, st.fridayMinutes ~/ 60, st.fridayMinutes % 60);
      while (at.weekday != DateTime.friday || !at.isAfter(now)) {
        at = at.add(const Duration(days: 1));
      }
      await _n.zonedSchedule(
        _id,
        t('fridayTitle'),
        t('fridayBody'),
        at,
        NotificationDetails(
          android: AndroidNotificationDetails('friday', t('fridayReminder'), importance: Importance.high, priority: Priority.high),
          iOS: const DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
      );
      return true;
    } catch (_) {
      return false;
    }
  }
}

// ═══════════════ ترجمة ملف مسجَّل ═══════════════

const _freeFileSeconds = 600; // عشر دقائق تجربة لغير المشترك

/// يختار ملفًا صوتيًا أو فيديو، فيُسمع كله ويُترجم ويُحفظ في السجل كأي محاضرة.
Future<Session?> importRecording(BuildContext context, AppSettings st) async {
  if (st.lang.deepgramCode == null) {
    toast(context, t('fileLangNo'));
    return null;
  }
  final pick = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['mp3', 'm4a', 'wav', 'aac', 'mp4', 'mov', 'ogg', 'opus', 'flac', 'webm', 'm4v']);
  final path = pick?.files.single.path;
  if (path == null || !context.mounted) return null;
  final file = File(path);
  // المدة، لنعرف هل تكفيها التجربة المجانية
  var secs = 0;
  final probe = AudioPlayer();
  try {
    secs = (await probe.setFilePath(path))?.inSeconds ?? 0;
  } catch (_) {}
  await probe.dispose();
  final prefs = await SharedPreferences.getInstance();
  final freeLeft = prefs.getInt('fileFreeLeft') ?? _freeFileSeconds;
  if (!Pro.I.subscribed && (secs == 0 || secs > freeLeft)) {
    if (!context.mounted) return null;
    final go = await iosConfirm(context,
        title: t('fileProTitle'), body: t('fileProBody', {'n': freeLeft ~/ 60}), yes: t('subscribe'), no: t('cancel'));
    if (!go || !context.mounted) return null;
    await openPaywall(context);
    if (!Pro.I.subscribed) return null;
  }
  if (!context.mounted) return null;
  final step = ValueNotifier<String>(t('fileListening'));
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Center(
        child: Glass(
          radius: 26,
          tint: 0.9,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 22),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CupertinoActivityIndicator(radius: 14),
              const SizedBox(height: 14),
              ValueListenableBuilder(
                valueListenable: step,
                builder: (c, v, _) => Text(v,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800, color: Theme.of(c).colorScheme.onSurface, decoration: TextDecoration.none)),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
  Session? out;
  try {
    final tk = await Cloud.deepgramToken();
    if (tk == null) throw Exception('no token');
    Future<http.StreamedResponse> ask(String model) async {
      final req = http.StreamedRequest(
          'POST',
          Uri.https('api.deepgram.com', '/v1/listen', {
            'model': model,
            'language': st.lang.deepgramCode!,
            'smart_format': 'true',
            'punctuate': 'true',
            'utterances': 'true',
          }));
      req.headers['Authorization'] = 'Bearer $tk';
      req.headers['Content-Type'] = 'audio/*';
      req.contentLength = await file.length();
      file.openRead().listen(req.sink.add, onDone: req.sink.close, onError: (_) => req.sink.close());
      return req.send().timeout(const Duration(minutes: 20));
    }

    var res = await ask('nova-3');
    if (res.statusCode == 400) res = await ask('nova-2');
    final body = await res.stream.bytesToString();
    if (res.statusCode != 200) throw Exception('deepgram ${res.statusCode}');
    final j = jsonDecode(body) as Map;
    final utt = ((j['results'] as Map?)?['utterances'] as List?) ?? const [];
    final now = DateTime.now();
    final name = path.split('/').last.replaceAll(RegExp(r'\.[A-Za-z0-9]+$'), '');
    final s = Session(
        id: now.millisecondsSinceEpoch.toString(), title: name, created: now, sourceLang: st.sourceLang, targetLang: st.targetLang);
    for (final u in utt) {
      final text = ((u as Map)['transcript'] ?? '').toString().trim();
      if (text.isNotEmpty) s.segments.add(Segment(t: (((u['start'] ?? 0) as num) * 1000).round(), src: text));
    }
    if (s.segments.isEmpty) throw Exception('empty');
    s.durationMs = secs * 1000;
    final tr = Translator(st);
    for (var i = 0; i < s.segments.length; i++) {
      step.value = t('fileTranslating', {'a': i + 1, 'b': s.segments.length});
      final prev = [for (var k = (i - 3).clamp(0, i); k < i; k++) s.segments[k].src];
      try {
        s.segments[i].ar = await tr.translate(s.segments[i].src, prev);
      } catch (_) {}
    }
    tr.dispose();
    final ext = path.split('.').last.toLowerCase();
    if (ext == 'm4a' || ext == 'wav') {
      await file.copy(await Store.audioPath(s.id, ext: ext));
      s.hasAudio = true;
    }
    await Store.save(s);
    if (!Pro.I.subscribed) await prefs.setInt('fileFreeLeft', (freeLeft - secs).clamp(0, _freeFileSeconds));
    out = s;
  } catch (_) {
    if (context.mounted) toast(context, t('fileFailed'));
  }
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  return out;
}

// ═══════════════ مكتبة الخطب العامة ═══════════════

int fridayNumber(DateTime d) {
  if (d.weekday != DateTime.friday) return 0;
  return ((d.difference(DateTime(d.year, 1, 1)).inDays) ~/ 7) + 1;
}

/// نشر خطبة في المكتبة: للمشترك، وبشرط اسم الشيخ والمسجد والمكان.
Future<void> publishLecture(BuildContext context, Session s) async {
  if (!Pro.I.subscribed) {
    final go = await iosConfirm(context, title: t('libProTitle'), body: t('libProBody'), yes: t('subscribe'), no: t('cancel'));
    if (!go || !context.mounted) return;
    await openPaywall(context);
    if (!Pro.I.subscribed || !context.mounted) return;
  }
  if (s.lat == null) {
    // المكان شرط للنشر: نأخذه تلقائيًا، وإن رُفض الإذن نشرح طريق تفعيله
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
      if (!context.mounted) return;
      final open = await iosConfirm(context, title: t('locNeedTitle'), body: t('locNeedBody'), yes: t('openSettings'), no: t('cancel'));
      if (open) await Geolocator.openAppSettings();
      return;
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 20)));
      s.lat = pos.latitude;
      s.lng = pos.longitude;
      await Store.save(s);
    } catch (_) {
      if (context.mounted) toast(context, t('locFailed'));
      return;
    }
  }
  if (!context.mounted) return;
  if (s.sheikh.isEmpty || s.mosque.isEmpty) {
    toast(context, t('libNeedInfo'));
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LectureInfoPage(session: s)));
    if (s.sheikh.isEmpty || s.mosque.isEmpty || !context.mounted) return;
  }
  final ok = await iosConfirm(context, title: t('libPublishQ'), body: t('libPublishBody'), yes: t('libPublish'), no: t('cancel'));
  if (!ok) return;
  try {
    final d = s.created;
    final r = await http
        .post(Uri.parse('$kCloudApi/lib/publish'),
            headers: {'x-app': 'masjid-translate', 'content-type': 'application/json'},
            body: jsonEncode({
              'title': s.title,
              'sheikh': s.sheikh,
              'mosque': s.mosque,
              'city': s.place,
              'date': '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}',
              'friday': fridayNumber(d),
              'src': s.sourceLang,
              'tgt': s.targetLang,
              'lat': s.lat,
              'lng': s.lng,
              'dur': s.durationMs,
              'summary': s.summary,
              'segs': [
                for (final e in s.segments) {'t': e.t, 'ar': e.ar, 'src': e.src}
              ],
            }))
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) throw Exception();
    if (context.mounted) toast(context, t('libPublished'));
  } catch (_) {
    if (context.mounted) toast(context, t('liveFailed'));
  }
}

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> {
  List _items = [];
  bool _loading = true;
  String _q = '';
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final my = ++_req;
    try {
      final r = await http
          .get(Uri.parse('$kCloudApi/lib/list?q=${Uri.encodeQueryComponent(_q)}'))
          .timeout(const Duration(seconds: 12));
      if (my != _req || !mounted) return;
      setState(() {
        _items = r.statusCode == 200 ? ((jsonDecode(utf8.decode(r.bodyBytes)) as Map)['items'] as List) : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted && my == _req) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return KitPage(
      title: t('library'),
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        IosSearchField(
            hint: t('libSearch'),
            onChanged: (v) {
              _q = v.trim();
              _load();
            }),
        if (_loading)
          const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CupertinoActivityIndicator(radius: 14)))
        else if (_items.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 60, 32, 0),
            child: Text(t('libEmpty'), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.7)),
          )
        else
          GroupCard(children: [
            for (final e in _items)
              GroupTile(
                icon: CupertinoIcons.book_fill,
                color: IosColors.green,
                title: '${e['title']}',
                subtitle: [
                  '${e['sheikh']}',
                  '${e['mosque']}',
                  if ('${e['city']}'.isNotEmpty) '${e['city']}',
                  '${e['date']}',
                  if ((e['friday'] ?? 0) > 0) t('fridayNo', {'n': e['friday']}),
                ].join('  •  '),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LibraryItemPage(id: '${e['id']}'))),
              ),
          ]),
      ]),
    );
  }
}

class LibraryItemPage extends StatefulWidget {
  final String id;
  const LibraryItemPage({super.key, required this.id});
  @override
  State<LibraryItemPage> createState() => _LibraryItemPageState();
}

class _LibraryItemPageState extends State<LibraryItemPage> {
  Map? _e;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    () async {
      try {
        final r = await http.get(Uri.parse('$kCloudApi/lib/get?id=${widget.id}')).timeout(const Duration(seconds: 15));
        if (r.statusCode != 200) throw Exception();
        if (mounted) setState(() => _e = jsonDecode(utf8.decode(r.bodyBytes)) as Map);
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
    }();
  }

  Future<void> _menu() async {
    final dev = (await SharedPreferences.getInstance()).getString('devCode') ?? '';
    if (!mounted) return;
    final v = await showGlassActions(context, items: [
      GlassAction('report', CupertinoIcons.flag, t('libReport')),
      if (dev.isNotEmpty) GlassAction('delete', CupertinoIcons.trash, t('deleteLecture'), danger: true),
    ]);
    if (v == null) return;
    try {
      await http.post(Uri.parse(v == 'report'
          ? '$kCloudApi/lib/report?id=${widget.id}'
          : '$kCloudApi/lib/delete?id=${widget.id}&code=${Uri.encodeQueryComponent(dev)}'));
      if (!mounted) return;
      toast(context, v == 'report' ? t('libReported') : t('allDeleted'));
      if (v == 'delete') Navigator.of(context).pop();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final e = _e;
    if (e == null) {
      return KitPage(
          title: t('library'),
          body: Center(
              child: _failed
                  ? Text(t('liveFailed'), style: TextStyle(color: cs.onSurfaceVariant))
                  : const CupertinoActivityIndicator(radius: 14)));
    }
    final segs = (e['segs'] as List?) ?? const [];
    final tgtRtl = langOf('${e['tgt']}').rtl, srcRtl = langOf('${e['src']}').rtl;
    final lat = (e['lat'] as num?)?.toDouble(), lng = (e['lng'] as num?)?.toDouble();
    return KitPage(
      title: '${e['title']}',
      actions: [GlassCircle(CupertinoIcons.ellipsis, size: 38, tip: t('more'), onTap: _menu)],
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        itemCount: segs.length + 1,
        itemBuilder: (_, k) {
          if (k == 0) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('${e['sheikh']}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                    [
                      '${e['mosque']}',
                      if ('${e['city']}'.isNotEmpty) '${e['city']}',
                      '${e['date']}',
                      if ((e['friday'] ?? 0) > 0) t('fridayNo', {'n': e['friday']}),
                    ].join('  •  '),
                    style: TextStyle(fontSize: 13, height: 1.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
                if ('${e['summary'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('${e['summary']}',
                      textDirection: tgtRtl ? TextDirection.rtl : TextDirection.ltr, style: const TextStyle(fontSize: 14.5, height: 1.7)),
                ],
                if (lat != null && lng != null) ...[const SizedBox(height: 10), MiniMap(lat: lat, lng: lng, height: 110)],
              ]),
            );
          }
          final s = segs[k - 1] as Map;
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(20)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${s['ar']}',
                  textDirection: tgtRtl ? TextDirection.rtl : TextDirection.ltr,
                  style: TextStyle(fontFamily: fontFor('${s['ar']}'), fontSize: 17, height: 1.65, fontWeight: FontWeight.w600)),
              if ('${s['src']}'.isNotEmpty) ...[
                const Divider(height: 18),
                Text('${s['src']}',
                    textDirection: srcRtl ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(fontFamily: fontFor('${s['src']}'), fontSize: 13.5, height: 1.55, color: cs.onSurfaceVariant)),
              ],
            ]),
          );
        },
      ),
    );
  }
}
