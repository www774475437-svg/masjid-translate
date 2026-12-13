import 'dart:convert';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'i18n.dart';
import 'kit.dart';
import 'models.dart';
import 'quran.dart';
import 'settings.dart';
import 'verse_ui.dart';

// ═══════════════ رأس صفحة المحاضرة: المعلومات والملخّص ═══════════════

/// يظهر أعلى المحاضرة المحفوظة: معلومات الشيخ والمسجد والمكان، وملخّص الخطبة.
class LectureHeader extends StatefulWidget {
  final Session session;
  final VoidCallback onChanged;
  const LectureHeader({super.key, required this.session, required this.onChanged});
  @override
  State<LectureHeader> createState() => _LectureHeaderState();
}

class _LectureHeaderState extends State<LectureHeader> {
  bool _summarizing = false;
  bool _open = true;
  Session get s => widget.session;

  Future<void> _summarize() async {
    if (_summarizing || s.segments.isEmpty) return;
    setState(() => _summarizing = true);
    try {
      s.summary = await summarizeLecture(s);
      await Store.save(s);
      widget.onChanged();
    } catch (_) {
      if (mounted) toast(context, t('summaryFailed'));
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  Future<void> _edit() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LectureInfoPage(session: s)));
    widget.onChanged();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tgtRtl = langOf(s.targetLang).rtl;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // معلومات المحاضرة
      _Card(
        onTap: _edit,
        child: s.hasInfo
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (s.sheikh.isNotEmpty) _InfoRow(CupertinoIcons.person_fill, IosColors.indigo, s.sheikh),
                if (s.mosque.isNotEmpty) _InfoRow(CupertinoIcons.building_2_fill, IosColors.teal, s.mosque),
                if (s.place.isNotEmpty || s.lat != null)
                  _InfoRow(CupertinoIcons.location_solid, IosColors.red, s.place.isNotEmpty ? s.place : t('onMap')),
                if (s.notes.isNotEmpty) _InfoRow(CupertinoIcons.pencil, IosColors.orange, s.notes, lines: 3),
                if (s.lat != null && s.lng != null) ...[
                  const SizedBox(height: 8),
                  MiniMap(lat: s.lat!, lng: s.lng!, height: 120),
                ],
              ])
            : Row(children: [
                const IconSquare(CupertinoIcons.info_circle_fill, color: IosColors.indigo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('addInfo'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(t('addInfoSub'), style: TextStyle(fontSize: 12.5, height: 1.45, color: cs.onSurfaceVariant)),
                  ]),
                ),
                Icon(Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right,
                    size: 18, color: cs.outline),
              ]),
      ),
      // الملخّص
      _Card(
        onTap: s.summary.isEmpty ? _summarize : () => setState(() => _open = !_open),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const IconSquare(CupertinoIcons.doc_text_search, color: IosColors.purple),
            const SizedBox(width: 12),
            Expanded(
              child: Text(s.summary.isEmpty ? t('summarize') : t('summary'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
            if (_summarizing)
              const CupertinoActivityIndicator()
            else if (s.summary.isNotEmpty) ...[
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: s.summary));
                  toast(context, t('copied'));
                },
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(CupertinoIcons.doc_on_doc, size: 18, color: cs.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: _summarize,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(CupertinoIcons.arrow_counterclockwise, size: 18, color: cs.onSurfaceVariant),
                ),
              ),
              Icon(_open ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down, size: 16, color: cs.outline),
            ] else
              Text(t('summarizeTap'), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: accentOf(context))),
          ]),
          if (s.summary.isNotEmpty)
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              alignment: Alignment.topCenter,
              child: _open
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(s.summary,
                          textDirection: tgtRtl ? TextDirection.rtl : TextDirection.ltr,
                          style: const TextStyle(fontSize: 15, height: 1.75, fontWeight: FontWeight.w600)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
        ]),
      ),
      const SizedBox(height: 4),
    ]);
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Card({required this.child, this.onTap});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap == null
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    onTap!();
                  },
            child: Padding(padding: const EdgeInsets.all(14), child: child),
          ),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final int lines;
  const _InfoRow(this.icon, this.color, this.text, {this.lines = 1});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          IconSquare(icon, color: color, size: 26),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(text,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.45)),
            ),
          ),
        ]),
      );
}

// ═══════════════ الخريطة ═══════════════

class MiniMap extends StatelessWidget {
  final double lat, lng, height;
  const MiniMap({super.key, required this.lat, required this.lng, this.height = 160});
  @override
  Widget build(BuildContext context) {
    final p = LatLng(lat, lng);
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: height,
        child: Stack(children: [
          FlutterMap(
            options: MapOptions(
              initialCenter: p,
              initialZoom: 15.5,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
              onTap: (_, __) => openInMaps(lat, lng),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.abualathari.masjidTranslate',
              ),
              MarkerLayer(markers: [
                Marker(
                  point: p,
                  width: 40,
                  height: 40,
                  alignment: Alignment.topCenter,
                  child: const Icon(CupertinoIcons.location_solid, color: IosColors.red, size: 36),
                ),
              ]),
            ],
          ),
          PositionedDirectional(
            bottom: 4,
            end: 8,
            child: Text('© OpenStreetMap',
                style: TextStyle(fontSize: 9, color: Colors.black.withValues(alpha: 0.6), fontFamily: 'System')),
          ),
        ]),
      ),
    );
  }
}

Future<void> openInMaps(double lat, double lng) async {
  final apple = Uri.parse('https://maps.apple.com/?ll=$lat,$lng&q=$lat,$lng');
  final google = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
  await launchUrl(Platform.isIOS ? apple : google, mode: LaunchMode.externalApplication);
}

// ═══════════════ صفحة معلومات المحاضرة ═══════════════

class LectureInfoPage extends StatefulWidget {
  final Session session;
  const LectureInfoPage({super.key, required this.session});
  @override
  State<LectureInfoPage> createState() => _LectureInfoPageState();
}

class _LectureInfoPageState extends State<LectureInfoPage> {
  late final _sheikh = TextEditingController(text: widget.session.sheikh);
  late final _mosque = TextEditingController(text: widget.session.mosque);
  late final _place = TextEditingController(text: widget.session.place);
  late final _notes = TextEditingController(text: widget.session.notes);
  double? _lat, _lng;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _lat = widget.session.lat;
    _lng = widget.session.lng;
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) toast(context, t('locDenied'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)));
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (_) {
      if (mounted) toast(context, t('locFailed'));
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _save() async {
    final s = widget.session;
    s.sheikh = _sheikh.text.trim();
    s.mosque = _mosque.text.trim();
    s.place = _place.text.trim();
    s.notes = _notes.text.trim();
    s.lat = _lat;
    s.lng = _lng;
    await Store.save(s);
    if (mounted) Navigator.of(context).pop();
  }

  Widget _field(TextEditingController c, IconData icon, Color color, String hint, {int lines = 1}) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Row(crossAxisAlignment: lines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          Padding(padding: EdgeInsets.only(top: lines > 1 ? 10 : 0), child: IconSquare(icon, color: color)),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: c,
              minLines: lines,
              maxLines: lines > 1 ? 8 : 1,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              decoration: InputDecoration(hintText: hint, border: InputBorder.none),
            ),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return KitPage(
      title: t('lectureInfo'),
      actions: [
        TextButton(onPressed: _save, child: Text(t('save'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
      ],
      body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
        GroupCard(title: t('whoWhere'), children: [
          _field(_sheikh, CupertinoIcons.person_fill, IosColors.indigo, t('sheikhName')),
          _field(_mosque, CupertinoIcons.building_2_fill, IosColors.teal, t('mosqueName')),
          _field(_place, CupertinoIcons.map_fill, IosColors.green, t('placeDesc')),
        ]),
        GroupCard(title: t('location'), footer: t('locFooter'), children: [
          if (_lat != null && _lng != null)
            Padding(padding: const EdgeInsets.all(12), child: MiniMap(lat: _lat!, lng: _lng!)),
          GroupTile(
            icon: CupertinoIcons.location_fill,
            color: IosColors.blue,
            title: _lat == null ? t('useMyLocation') : t('updateLocation'),
            trailing: _locating ? const CupertinoActivityIndicator() : null,
            onTap: _locating ? null : _locate,
          ),
          if (_lat != null)
            GroupTile(
              icon: CupertinoIcons.xmark_circle_fill,
              color: IosColors.gray,
              title: t('removeLocation'),
              onTap: () => setState(() {
                _lat = null;
                _lng = null;
              }),
            ),
        ]),
        GroupCard(title: t('notes'), children: [
          _field(_notes, CupertinoIcons.pencil, IosColors.orange, t('notesHint'), lines: 4),
        ]),
      ]),
    );
  }
}

// ═══════════════ الملخّص بالذكاء الاصطناعي ═══════════════

/// يلخّص الخطبة ويقسّمها إلى فقرات بعناوين، بطلب واحد من الذكاء الاصطناعي.
Future<String> summarizeLecture(Session s) async {
  final tgt = langOf(s.targetLang);
  final body = StringBuffer();
  for (var i = 0; i < s.segments.length; i++) {
    final e = s.segments[i];
    final line = e.ar.trim().isNotEmpty ? e.ar.trim() : e.src.trim();
    if (line.isNotEmpty) body.writeln('[$i] $line');
    if (body.length > 16000) break;
  }
  final prompt = 'You summarize Islamic lectures and Friday sermons (khutbah). Each sentence below starts with its number in brackets. '
      'Reply with JSON only, no code fences: {"summary": "...", "sections": [{"i": 0, "title": "..."}]}. '
      '"summary" (in ${tgt.englishName}): one line with the topic, then 3 to 6 short bullet lines starting with "• " with the main lessons in order. '
      '"sections": 2 to 7 parts of the talk in order; "i" is the number of the first sentence of the part and "title" is a short title in ${tgt.englishName} '
      '(for example the introduction, each main topic, the second khutbah, the closing supplication). '
      'Keep Quran verses and hadith wording as said; do not invent anything that is not in the text.\n\n'
      'Lecture text:\n$body';
  var out = (await Cloud.gemini(prompt)).trim();
  out = out.replaceAll(RegExp(r'^```[a-z]*\s*|\s*```$'), '');
  try {
    final j = jsonDecode(out.substring(out.indexOf('{'), out.lastIndexOf('}') + 1)) as Map;
    final secs = <int, String>{};
    for (final x in (j['sections'] as List? ?? const [])) {
      final i = (x['i'] as num?)?.toInt();
      final title = '${x['title'] ?? ''}'.trim();
      if (i != null && i >= 0 && i < s.segments.length && title.isNotEmpty) secs[i] = title;
    }
    s.sections = secs;
    final sum = '${j['summary'] ?? ''}'.trim();
    if (sum.isNotEmpty) return sum;
  } catch (_) {}
  return out;
}

// ═══════════════ ملف PDF ═══════════════

Future<File> lecturePdf(Session s) async {
  final src = langOf(s.sourceLang), tgt = langOf(s.targetLang);
  final base = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Medium.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Bold.ttf'));
  final quran = pw.Font.ttf(await rootBundle.load('assets/fonts/UthmanicHafs.ttf'));
  // خطوط إضافية للغات التي لا يحويها خط التطبيق (تُنزّل مرة واحدة، وإن تعذّر نكمل بدونها)
  final extra = <pw.Font>[];
  Future<void> add(Future<pw.Font> Function() f) async {
    try {
      extra.add(await f());
    } catch (_) {}
  }

  for (final code in {s.sourceLang, s.targetLang}) {
    switch (code) {
      case 'ur':
      case 'fa':
        await add(PdfGoogleFonts.notoNaskhArabicRegular);
      case 'hi':
        await add(PdfGoogleFonts.notoSansDevanagariRegular);
      case 'bn':
        await add(PdfGoogleFonts.notoSansBengaliRegular);
      case 'zh':
        await add(PdfGoogleFonts.notoSansSCRegular);
      case 'ja':
        await add(PdfGoogleFonts.notoSansJPRegular);
      case 'ru':
        await add(PdfGoogleFonts.notoSansRegular);
    }
  }
  final theme = pw.ThemeData.withFont(base: base, bold: bold, fontFallback: extra);
  final tDir = tgt.rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final sDir = src.rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  const blue = PdfColor.fromInt(0xFF1E5BD8);
  const muted = PdfColor.fromInt(0xFF5C6478);
  final ui = I18n.rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr;
  final info = [
    if (s.sheikh.isNotEmpty) '${t('sheikhName')}: ${s.sheikh}',
    if (s.mosque.isNotEmpty) '${t('mosqueName')}: ${s.mosque}',
    if (s.place.isNotEmpty) '${t('placeDesc')}: ${s.place}',
    fmtDate(s.created),
    '${langLabel(src)} → ${langLabel(tgt)}',
  ];
  final doc = pw.Document(theme: theme, title: s.title, author: 'ترجمة المسجد');
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(42, 40, 42, 40),
    textDirection: ui,
    footer: (ctx) => pw.Container(
      alignment: pw.Alignment.center,
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Text('${t('appName')} • ${ctx.pageNumber}/${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 9, color: muted)),
    ),
    build: (ctx) => [
      pw.Text(s.title, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: blue)),
      pw.SizedBox(height: 6),
      for (final l in info) pw.Text(l, style: const pw.TextStyle(fontSize: 10.5, color: muted)),
      if (s.notes.isNotEmpty) ...[pw.SizedBox(height: 4), pw.Text(s.notes, style: const pw.TextStyle(fontSize: 10.5, color: muted))],
      pw.SizedBox(height: 12),
      if (s.summary.isNotEmpty)
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          margin: const pw.EdgeInsets.only(bottom: 14),
          decoration: pw.BoxDecoration(color: const PdfColor.fromInt(0xFFEEF3FD), borderRadius: pw.BorderRadius.circular(10)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            pw.Text(t('summary'), style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold, color: blue)),
            pw.SizedBox(height: 4),
            pw.Text(s.summary, textDirection: tDir, style: const pw.TextStyle(fontSize: 11.5, lineSpacing: 3)),
          ]),
        ),
      for (final e in s.segments)
        pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 10),
          padding: const pw.EdgeInsets.only(bottom: 8),
          decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColor.fromInt(0xFFE3E7EF), width: 0.6))),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
            pw.Text(fmtDuration(e.t), style: const pw.TextStyle(fontSize: 8.5, color: muted)),
            if (e.ar.trim().isNotEmpty)
              pw.Text(e.ar.trim(), textDirection: tDir, style: const pw.TextStyle(fontSize: 13.5, lineSpacing: 3)),
            if (e.q != null && Quran.I.ready) ...[
              pw.SizedBox(height: 4),
              pw.Text('﴿${versesText(e.q![0], e.q![1])}﴾',
                  textDirection: pw.TextDirection.rtl, style: pw.TextStyle(font: quran, fontSize: 15, lineSpacing: 4)),
              pw.Text(verseRef(e.q![0], e.q![1], tgt.code == 'ar'), style: const pw.TextStyle(fontSize: 9, color: blue)),
            ],
            if (e.src.trim().isNotEmpty) ...[
              pw.SizedBox(height: 3),
              pw.Text(e.src.trim(), textDirection: sDir, style: const pw.TextStyle(fontSize: 10.5, color: muted, lineSpacing: 2)),
            ],
          ]),
        ),
    ],
  ));
  final dir = await getTemporaryDirectory();
  final safe = s.title.replaceAll(RegExp(r'[^\w؀-ۿ\s-]'), '').trim();
  final f = File('${dir.path}/${safe.isEmpty ? 'lecture' : safe}.pdf');
  await f.writeAsBytes(await doc.save());
  return f;
}
