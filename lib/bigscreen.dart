import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';
import 'kit.dart';
import 'live_controller.dart';
import 'settings.dart';

/// وضع الشاشة الكبيرة: الترجمة بخط ضخم وبالعرض، لعرضها على شاشة المسجد أو التلفاز.
/// خلفية سوداء ونص أبيض، والجملة السابقة باهتة فوق الجملة الحالية.
class BigScreenPage extends StatefulWidget {
  final LiveController c;
  final AppSettings settings;
  const BigScreenPage({super.key, required this.c, required this.settings});
  @override
  State<BigScreenPage> createState() => _BigScreenPageState();
}

class _BigScreenPageState extends State<BigScreenPage> {
  bool _chrome = true;
  double _scale = 1;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    widget.c.addListener(_on);
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _chrome = false);
    });
  }

  void _on() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.c.removeListener(_on);
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final segs = widget.c.session?.segments ?? const [];
    final rtl = widget.settings.target.rtl;
    final now = widget.c.pendingAr.trim();
    final last = segs.isEmpty ? '' : segs.last.ar.trim();
    final prev = segs.length < 2 ? '' : segs[segs.length - 2].ar.trim();
    // إن كانت الجملة الحالية فارغة تظهر آخر جملة مكانها
    final main = now.isNotEmpty ? now : last;
    final above = now.isNotEmpty ? last : prev;
    final size = MediaQuery.sizeOf(context);
    final big = (size.height * 0.11 * _scale).clamp(26.0, 120.0);
    final dir = rtl ? TextDirection.rtl : TextDirection.ltr;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _chrome = !_chrome),
        child: PinchToResize(
          value: _scale * 20,
          min: 10,
          max: 40,
          onChanged: (v) => setState(() => _scale = v / 20),
          child: Stack(children: [
            Positioned.fill(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: size.width * 0.06, vertical: size.height * 0.08),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (above.isNotEmpty)
                    Flexible(
                      child: Text(above,
                          textDirection: dir,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white38, fontSize: big * 0.62, height: 1.45, fontWeight: FontWeight.w700)),
                    ),
                  SizedBox(height: size.height * 0.04),
                  Flexible(
                    flex: 3,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: Text(main.isEmpty ? t('bigWaiting') : main,
                          key: ValueKey(main.isEmpty ? '' : main.split(' ').first + main.length.toString()),
                          textDirection: dir,
                          textAlign: TextAlign.center,
                          maxLines: 4,
                          overflow: TextOverflow.fade,
                          style: TextStyle(
                              color: main.isEmpty ? Colors.white38 : Colors.white,
                              fontSize: big,
                              height: 1.45,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ]),
              ),
            ),
            // الأزرار تظهر بلمسة وتختفي وحدها
            AnimatedOpacity(
              opacity: _chrome ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: IgnorePointer(
                ignoring: !_chrome,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(children: [
                      GlassCircle(CupertinoIcons.xmark, tip: t('close'), onTap: () => Navigator.of(context).pop()),
                      const Spacer(),
                      GlassCircle(CupertinoIcons.minus, tip: t('smaller'), onTap: () => setState(() => _scale = (_scale - 0.1).clamp(0.5, 2.0))),
                      const SizedBox(width: 8),
                      GlassCircle(CupertinoIcons.plus, tip: t('bigger'), onTap: () => setState(() => _scale = (_scale + 0.1).clamp(0.5, 2.0))),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
