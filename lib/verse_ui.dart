import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';
import 'kit.dart';
import 'quran.dart';

/// نص الآيات من lo إلى hi بالرسم العثماني، وبعد كل آية رقمها.
String versesText(int lo, int hi) {
  final b = StringBuffer();
  for (var g = lo; g <= hi; g++) {
    final (_, a) = Quran.I.sa(g);
    b.write('${Quran.I.uthmani(g)} ${_endMark(a)} ');
  }
  return b.toString().trim();
}

String _endMark(int a) {
  const d = '٠١٢٣٤٥٦٧٨٩';
  return '۝${a.toString().split('').map((c) => d[int.parse(c)]).join()}';
}

/// الإحالة بلغة الترجمة: «سورة البقرة: ٢٥٥» أو «Surah Al-Baqarah 2:255».
String verseRef(int lo, int hi, bool arabic) => arabic ? Quran.I.refAr(lo, hi) : Quran.I.refEn(lo, hi);

/// كتلة الآية تحت الجملة: الإحالة ثم نص الآية، وبالضغط يفتح التفسير.
class VerseBlock extends StatelessWidget {
  final List<int> q;
  final bool arabicTarget; // لغة الترجمة عربية؟ وإلا تظهر الترجمة الإنجليزية مع الآية
  final double fontSize;
  const VerseBlock({super.key, required this.q, required this.arabicTarget, required this.fontSize});

  @override
  Widget build(BuildContext context) {
    if (!Quran.I.ready) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final acc = accentOf(context);
    final lo = q[0], hi = q[1];
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: acc.withValues(alpha: isDark(context) ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.selectionClick();
            showVerseSheet(context, lo, hi);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Icon(CupertinoIcons.book, size: 17, color: acc),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(verseRef(lo, hi, arabicTarget),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: acc)),
                ),
                Text(t('tafsirBtn'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                Icon(Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right,
                    size: 18, color: cs.onSurfaceVariant),
              ]),
              const SizedBox(height: 6),
              Text(versesText(lo, hi),
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: fontSize * 1.0, height: 1.9, color: cs.onSurface)),
              if (!arabicTarget) ...[
                const SizedBox(height: 6),
                Text([for (var g = lo; g <= hi; g++) Quran.I.english(g)].join(' '),
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.left,
                    style: TextStyle(fontSize: fontSize * 0.62, height: 1.5, color: cs.onSurfaceVariant)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// صفحة الآية: نصها، وترجمتها الإنجليزية، و«المختصر في التفسير» بالعربية والإنجليزية.
Future<void> showVerseSheet(BuildContext context, int lo, int hi) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _VerseSheet(lo: lo, hi: hi),
  );
}

class _VerseSheet extends StatefulWidget {
  final int lo, hi;
  const _VerseSheet({required this.lo, required this.hi});
  @override
  State<_VerseSheet> createState() => _VerseSheetState();
}

class _VerseSheetState extends State<_VerseSheet> {
  int _tab = I18n.ui == 'ar' ? 0 : 1; // 0 التفسير بالعربية، 1 بالإنجليزية
  final Map<int, String> _txt = {};

  @override
  void initState() {
    super.initState();
    _load(0);
    _load(1);
  }

  Future<void> _load(int tab) async {
    final b = StringBuffer();
    for (var g = widget.lo; g <= widget.hi; g++) {
      final s = await Quran.I.tafsir(g, tab == 0 ? 'ar' : 'en');
      if (widget.hi > widget.lo) {
        final (_, a) = Quran.I.sa(g);
        b.writeln(tab == 0 ? '﴿$a﴾' : '($a)');
      }
      b.writeln(s);
      b.writeln();
    }
    if (mounted) setState(() => _txt[tab] = b.toString().trim());
  }

  void _copy() {
    final lo = widget.lo, hi = widget.hi;
    final text = '${versesText(lo, hi)}\n[${Quran.I.refAr(lo, hi)}]\n\n'
        '${[for (var g = lo; g <= hi; g++) Quran.I.english(g)].join(' ')}\n[${Quran.I.refEn(lo, hi)}]';
    Clipboard.setData(ClipboardData(text: text));
    toast(context, t('copied'));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final acc = accentOf(context);
    final lo = widget.lo, hi = widget.hi;
    final tafsir = _txt[_tab];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
          child: Glass(
            radius: 30,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 10),
              Container(width: 38, height: 5, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(3))),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                child: Row(children: [
                  Expanded(
                    child: Text(Quran.I.refAr(lo, hi),
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  ),
                  IconButton(onPressed: _copy, tooltip: t('copy'), icon: const Icon(CupertinoIcons.doc_on_doc, size: 20)),
                ]),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  children: [
                    Text(versesText(lo, hi),
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(fontFamily: 'UthmanicHafs', fontSize: 25, height: 2.0, color: cs.onSurface)),
                    const SizedBox(height: 10),
                    Text([for (var g = lo; g <= hi; g++) Quran.I.english(g)].join(' '),
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: TextStyle(fontSize: 15, height: 1.55, color: cs.onSurfaceVariant)),
                    Text('${Quran.I.refEn(lo, hi)} — Saheeh International',
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: TextStyle(fontSize: 11.5, color: cs.outline)),
                    const SizedBox(height: 18),
                    Text(t('tafsirTitle'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: acc)),
                    const SizedBox(height: 8),
                    SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 0, label: Text('العربية')),
                        ButtonSegment(value: 1, label: Text('English')),
                      ],
                      selected: {_tab},
                      onSelectionChanged: (v) => setState(() => _tab = v.first),
                    ),
                    const SizedBox(height: 12),
                    if (tafsir == null)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator(strokeWidth: 2.4)),
                      )
                    else
                      SelectableText(tafsir,
                          textAlign: _tab == 0 ? TextAlign.right : TextAlign.left,
                          textDirection: _tab == 0 ? TextDirection.rtl : TextDirection.ltr,
                          style: TextStyle(fontSize: 16, height: 1.75, color: cs.onSurface)),
                    const SizedBox(height: 10),
                    Text(t('tafsirSource'), style: TextStyle(fontSize: 11.5, color: cs.outline)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
