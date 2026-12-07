import 'package:flutter/material.dart';

import 'models.dart';

/// يعرض الجمل: بالعربية (الأساس) أو بلغة المحاضر الأصلية.
class TranscriptView extends StatelessWidget {
  final List<Segment> segments;
  final String partial;
  final bool arabic;
  final double fontSize;
  final ScrollController? controller;
  final void Function(Segment s)? onTap;

  const TranscriptView({
    super.key,
    required this.segments,
    required this.arabic,
    required this.fontSize,
    this.partial = '',
    this.controller,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final count = segments.length + (partial.isNotEmpty ? 1 : 0);
    if (count == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'ستظهر هنا الترجمة جملةً جملة أثناء المحاضرة',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.outline, fontSize: 16),
          ),
        ),
      );
    }
    return ListView.builder(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
      itemCount: count,
      itemBuilder: (_, i) {
        if (i == segments.length) {
          // الجملة التي يقولها المحاضر الآن
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              partial,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                  fontSize: fontSize * 0.8,
                  color: cs.outline,
                  fontStyle: FontStyle.italic),
            ),
          );
        }
        final s = segments[i];
        final text = arabic ? (s.ar.isEmpty ? '…' : s.ar) : s.src;
        return InkWell(
          onTap: onTap == null ? null : () => onTap!(s),
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 10),
                  child: Text(fmtDuration(s.t),
                      style: TextStyle(fontSize: 11, color: cs.outline)),
                ),
                Expanded(
                  child: Text(
                    text,
                    textDirection:
                        arabic ? TextDirection.rtl : TextDirection.ltr,
                    textAlign: arabic ? TextAlign.right : TextAlign.left,
                    style: TextStyle(fontSize: fontSize, height: 1.6),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
