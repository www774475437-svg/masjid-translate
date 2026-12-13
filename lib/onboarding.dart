import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glow.dart';
import 'i18n.dart';
import 'kit.dart';
import 'paywall.dart';
import 'pro.dart';

/// صفحات الترحيب عند أول فتح: ثلاث صفحات متحركة، ثم عرض التجربة المجانية،
/// ثم «لا تفوّت الفرصة» لمن أغلقه.
class Welcome extends StatefulWidget {
  final VoidCallback onDone;
  const Welcome({super.key, required this.onDone});
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  final _pages = PageController();
  int _page = 0;
  final _level = ValueNotifier<double>(0.4);
  Timer? _beat;

  @override
  void initState() {
    super.initState();
    var i = 0;
    const beats = [0.75, 0.3, 0.95, 0.45, 0.2, 0.85, 0.6, 0.25];
    _beat = Timer.periodic(const Duration(milliseconds: 380), (_) => _level.value = beats[i++ % beats.length]);
  }

  @override
  void dispose() {
    _beat?.cancel();
    _pages.dispose();
    _level.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    HapticFeedback.lightImpact();
    if (_page < 2) {
      _pages.nextPage(duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
      return;
    }
    await _finish();
  }

  Future<void> _finish() async {
    if (!Pro.I.subscribed) {
      final r = await openPaywall(context, welcome: true);
      if (!mounted) return;
      if (r == null && !Pro.I.subscribed) {
        // أغلق العرض: فرصة أخيرة
        await Navigator.of(context).push(PageRouteBuilder(
          opaque: false,
          barrierColor: Colors.black54,
          transitionDuration: const Duration(milliseconds: 380),
          pageBuilder: (_, __, ___) => const LastChance(),
          transitionsBuilder: (_, a, __, child) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.08), end: Offset.zero)
                  .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
              child: child,
            ),
          ),
        ));
      }
    }
    await Pro.I.setOnboarded();
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pages = [
      _Slide(
        art: _OrbArt(level: _level),
        title: t('ob1Title'),
        body: t('ob1Body'),
      ),
      _Slide(
        art: const _LiveArt(),
        title: t('ob2Title'),
        body: t('ob2Body'),
      ),
      _Slide(
        art: const _ToolsArt(),
        title: t('ob3Title'),
        body: t('ob3Body'),
      ),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SoftBackdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(9),
                  child: Image.asset('assets/icon.png', width: 34, height: 34),
                ),
                const SizedBox(width: 10),
                Text(t('appName'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: cs.onSurface)),
                const Spacer(),
                AnimatedOpacity(
                  opacity: _page < 2 ? 1 : 0,
                  duration: const Duration(milliseconds: 250),
                  child: TextButton(
                    onPressed: _page < 2 ? _finish : null,
                    child: Text(t('skip'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
                  ),
                ),
              ]),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) {
                  HapticFeedback.selectionClick();
                  setState(() => _page = i);
                },
                children: [
                  for (var i = 0; i < pages.length; i++) _Reveal(key: ValueKey('p$i-$_page'), active: _page == i, child: pages[i]),
                ],
              ),
            ),
            // النقاط
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < 3; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: _page == i ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: _page == i ? kAuraGradient : null,
                    color: _page == i ? null : cs.outlineVariant,
                  ),
                ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
              child: _BlackButton(label: _page < 2 ? t('continue') : t('getStarted'), onTap: _next),
            ),
          ]),
        ),
      ),
    );
  }
}

/// صفحة واحدة: رسم متحرك، ثم عنوان كبير وشرح قصير.
class _Slide extends StatelessWidget {
  final Widget art;
  final String title, body;
  const _Slide({required this.art, required this.title, required this.body});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: Center(child: art)),
        const SizedBox(height: 16),
        Text(title, style: TextStyle(fontSize: 31, fontWeight: FontWeight.w900, height: 1.25, color: cs.onSurface)),
        const SizedBox(height: 10),
        Text(body, style: TextStyle(fontSize: 16, height: 1.65, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
      ]),
    );
  }
}

/// يظهر المحتوى بنعومة: يصعد قليلًا ويتضح.
class _Reveal extends StatefulWidget {
  final Widget child;
  final bool active;
  const _Reveal({super.key, required this.child, required this.active});
  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  @override
  void initState() {
    super.initState();
    if (widget.active) _a.forward();
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = CurvedAnimation(parent: _a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: widget.active ? c : const AlwaysStoppedAnimation(1.0),
      child: SlideTransition(
        position: widget.active ? Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c) : const AlwaysStoppedAnimation(Offset.zero),
        child: widget.child,
      ),
    );
  }
}

/// الصفحة الأولى: كرة الصوت داخل بطاقة داكنة يدور حولها التوهّج.
class _OrbArt extends StatelessWidget {
  final ValueNotifier<double> level;
  const _OrbArt({required this.level});
  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: 0.92,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(36),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0B1A36), Color(0xFF12284F), Color(0xFF081226)],
            ),
            boxShadow: [BoxShadow(color: const Color(0xFF173A7A).withValues(alpha: 0.35), blurRadius: 30, offset: const Offset(0, 14))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            Positioned.fill(child: EdgeGlow(active: true, level: level, radius: 36)),
            Center(child: VoiceOrb(size: 190, level: level)),
            Positioned(
              left: 0,
              right: 0,
              bottom: 22,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
                    const SizedBox(width: 8),
                    Text(t('listening'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      );
}

/// الصفحة الثانية: جمل تظهر واحدة بعد أخرى، الأصل صغيرًا والترجمة كبيرة.
class _LiveArt extends StatefulWidget {
  const _LiveArt();
  @override
  State<_LiveArt> createState() => _LiveArtState();
}

class _LiveArtState extends State<_LiveArt> {
  int _shown = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 1300), (_) {
      if (mounted) setState(() => _shown = (_shown + 1) % 5);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lines = [
      (t('obS1'), t('obT1')),
      (t('obS2'), t('obT2')),
      (t('obS3'), t('obT3')),
    ];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < lines.length; i++)
        AnimatedSlide(
          offset: i < _shown ? Offset.zero : const Offset(0, 0.25),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutBack,
          child: AnimatedOpacity(
            opacity: i < _shown ? 1 : 0,
            duration: const Duration(milliseconds: 400),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Builder(builder: (_) {
                final card = Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(lines[i].$2,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.5, color: cs.onSurface)),
                    const SizedBox(height: 4),
                    Text(lines[i].$1,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.left,
                        style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, height: 1.4)),
                  ]),
                );
                final last = i == math.min(_shown, lines.length) - 1;
                return last
                    ? AuraFrame(fill: cs.surface, radius: 22, child: card)
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 14, offset: const Offset(0, 5))],
                        ),
                        child: card,
                      );
              }),
            ),
          ),
        ),
    ]);
  }
}

/// الصفحة الثالثة: ما يحفظه التطبيق ويقدّمه، في خانات متحركة.
class _ToolsArt extends StatefulWidget {
  const _ToolsArt();
  @override
  State<_ToolsArt> createState() => _ToolsArtState();
}

class _ToolsArtState extends State<_ToolsArt> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const items = [
      (CupertinoIcons.mic_fill, 'obF1', Color(0xFF2E6BE6)),
      (CupertinoIcons.book, 'obF2', Color(0xFF16A34A)),
      (CupertinoIcons.square_arrow_up, 'obF3', Color(0xFF7B61FF)),
      (CupertinoIcons.globe, 'obF4', Color(0xFFF08A24)),
    ];
    Widget tile(int i) {
      final f = items[i];
      return AnimatedBuilder(
        animation: _a,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, 6 * math.sin(_a.value * math.pi + i * 0.9)),
          child: child,
        ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cs.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: f.$3.withValues(alpha: 0.16), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [f.$3, Color.lerp(f.$3, Colors.white, 0.35)!]),
              ),
              child: Icon(f.$1, color: Colors.white, size: 23),
            ),
            const SizedBox(height: 12),
            Text(t(f.$2), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, height: 1.35, color: cs.onSurface)),
          ]),
        ),
      );
    }

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [Expanded(child: tile(0)), const SizedBox(width: 12), Expanded(child: tile(1))]),
      const SizedBox(height: 12),
      Row(children: [Expanded(child: tile(2)), const SizedBox(width: 12), Expanded(child: tile(3))]),
    ]);
  }
}

/// «لا تفوّت الفرصة»: بطاقة أخيرة فوق الشاشة، تُغلق بزر ×.
class LastChance extends StatelessWidget {
  const LastChance({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    final pro = Pro.I;
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
            decoration: BoxDecoration(color: dark ? const Color(0xFF111318) : Colors.white, borderRadius: BorderRadius.circular(32)),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Spacer(),
                GlassCircle(CupertinoIcons.xmark, size: 36, tip: t('close'), onTap: () => Navigator.of(context).pop()),
              ]),
              const Center(child: VoiceOrb(size: 110)),
              const SizedBox(height: 14),
              Text(t('lastTitle'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.3, color: cs.onSurface)),
              const SizedBox(height: 8),
              Text(t('lastBody', {'n': Pro.trialDays, 'price': pro.price}),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, height: 1.6, color: cs.onSurfaceVariant)),
              const SizedBox(height: 18),
              _BlackButton(
                label: t('proStartTrial', {'n': Pro.trialDays}),
                onTap: () async {
                  final ok = await pro.buy();
                  if (!context.mounted) return;
                  if (!ok) {
                    toast(context, t('proUnavailable'));
                    return;
                  }
                  Navigator.of(context).pop();
                },
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t('maybeLater'), style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// الزر الأسود الكبير بنبضة خفيفة تدعو للضغط.
class _BlackButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  const _BlackButton({required this.label, required this.onTap});
  @override
  State<_BlackButton> createState() => _BlackButtonState();
}

class _BlackButtonState extends State<_BlackButton> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat(reverse: true);
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final bg = dark ? Colors.white : Colors.black;
    final fg = dark ? Colors.black : Colors.white;
    return ScaleTransition(
      scale: Tween(begin: 1.0, end: 1.025).animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
      child: Pulse(
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(30),
          child: InkWell(
            borderRadius: BorderRadius.circular(30),
            onTap: () {
              HapticFeedback.mediumImpact();
              widget.onTap();
            },
            child: SizedBox(
              height: 60,
              width: double.infinity,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: Center(
                  key: ValueKey(widget.label),
                  child: Text(widget.label, style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
