import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';

/// أدوات الشكل الموحّدة للتطبيق كله، على نسق «تبيان القرآن» و«منتقيات الشعر»:
/// خلفية رمادية كإعدادات الآيفون، بطاقات بيضاء، أزرار زجاجية شفافة، ونبضة عند الضغط.

/// خط «تجوّل» لا يحوي حروف الأردية الخاصة (ے ہ ں ٹ ڈ ڑ…)، فخلطه مع خط آخر يقطّع الكلمات.
/// لذلك أي نص أردي يُعرض كله بخط الهاتف، فتتصل حروفه سليمة.
final _urdu = RegExp('[\u0679\u0688\u0691\u06BA\u06BE\u06C1\u06C3\u06D2\u06D3\u06D4]');
String? fontFor(String text) => _urdu.hasMatch(text) ? 'System' : null;

const kBrown = Color(0xFF1E5BD8); // الأزرق: لون التطبيق
const kBrownLight = Color(0xFF8AB4FF);
const kGold = Color(0xFF4F8CFF);
const kInk = Color(0xFF0E1A2E);

bool isDark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
Color accentOf(BuildContext c) => isDark(c) ? kBrownLight : kBrown;

ThemeData buildTheme(bool dark) {
  final bg = dark ? const Color(0xFF05070C) : const Color(0xFFF1F5FC);
  final accent = dark ? kBrownLight : kBrown;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF3A6FD8),
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: accent,
    secondary: kGold,
    surface: dark ? const Color(0xFF151517) : Colors.white,
    surfaceContainerLowest: dark ? const Color(0xFF000000) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF0B0E14) : const Color(0xFFF1F5FC),
    surfaceContainer: dark ? const Color(0xFF111113) : const Color(0xFFEFEFF4),
    surfaceContainerHigh: dark ? const Color(0xFF17171A) : const Color(0xFFEAEAEF),
    surfaceContainerHighest: dark ? const Color(0xFF1E1E22) : const Color(0xFFE4E4EA),
    primaryContainer: accent.withValues(alpha: dark ? 0.30 : 0.16),
    onPrimaryContainer: dark ? Colors.white : const Color(0xFF0E1F3D),
    outline: dark ? const Color(0xFF6C6C70) : const Color(0xFF8E8E93),
    outlineVariant: dark ? const Color(0xFF3A3A3C) : const Color(0xFFD1D1D6),
    onSurfaceVariant: dark ? const Color(0xFFB9B9BE) : const Color(0xFF5C5C61),
  );
  final font = I18n.ui == 'ur' ? 'System' : 'Tajawal';
  final ink = dark ? Colors.white : kInk;
  return ThemeData(
    useMaterial3: true,
    fontFamily: font,
    // عناوين آبل الكبيرة بخط التطبيق نفسه
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      primaryColor: accent,
      textTheme: CupertinoTextThemeData(
        primaryColor: accent,
        textStyle: TextStyle(fontFamily: font, fontSize: 16, color: ink),
        navLargeTitleTextStyle: TextStyle(fontFamily: font, fontSize: 33, fontWeight: FontWeight.w800, color: ink, height: 1.25),
        navTitleTextStyle: TextStyle(fontFamily: font, fontSize: 17, fontWeight: FontWeight.w800, color: ink),
      ),
    ),
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
    }),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
          fontSize: 17, fontWeight: FontWeight.w800, color: dark ? Colors.white : kInk),
    ),
    dividerTheme: DividerThemeData(color: dark ? Colors.white10 : const Color(0x1A000000)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.all(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected)
          ? accent
          : (dark ? const Color(0xFF39393D) : const Color(0xFFE9E9EA))),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
  );
}

/// الزجاج: ما خلفه يظهر مموّهًا تحت حافة مضيئة.
class Glass extends StatelessWidget {
  final Widget child;
  final double radius;
  final double tint;
  final bool lifted;
  const Glass({super.key, required this.child, this.radius = 28, this.tint = 1, this.lifted = true});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: lifted
            ? [
                BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.35 : 0.10), blurRadius: 22, offset: const Offset(0, 8)),
                BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.2 : 0.04), blurRadius: 3, offset: const Offset(0, 1)),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: r,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: dark
                    ? [Colors.white.withValues(alpha: 0.16 * tint), Colors.white.withValues(alpha: 0.07 * tint)]
                    : [Colors.white.withValues(alpha: 0.82 * tint), Colors.white.withValues(alpha: 0.62 * tint)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.18 : 0.9), width: 1.2),
            ),
            child: Material(type: MaterialType.transparency, child: child),
          ),
        ),
      ),
    );
  }
}

/// نبضة الزر تحت الإصبع: ينخفض قليلًا ثم يرتدّ.
class Pulse extends StatefulWidget {
  final Widget child;
  final double low;
  const Pulse({super.key, required this.child, this.low = 0.95});
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> {
  bool _down = false;
  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? widget.low : 1,
          duration: Duration(milliseconds: _down ? 90 : 460),
          curve: _down ? Curves.easeOut : Curves.elasticOut,
          child: widget.child,
        ),
      );
}

/// زر دائري زجاجي، بمقاس واحد في كل مكان.
class GlassCircle extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color? color;
  final String? tip;
  const GlassCircle(this.icon, {super.key, this.onTap, this.size = 44, this.color, this.tip});
  @override
  Widget build(BuildContext context) {
    final w = Glass(
      radius: size / 2,
      child: InkWell(
        customBorder: const CircleBorder(),
        splashColor: accentOf(context).withValues(alpha: 0.25),
        highlightColor: accentOf(context).withValues(alpha: 0.14),
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: SizedBox(
            width: size,
            height: size,
            child: Icon(icon, size: size * 0.48, color: color ?? (isDark(context) ? Colors.white : kInk))),
      ),
    );
    final b = Pulse(low: 0.9, child: w);
    return tip == null ? b : Tooltip(message: tip!, child: b);
  }
}

/// زر الرجوع الدائري.
class CrystalBack extends StatelessWidget {
  final VoidCallback? onTap;
  final String? tip;
  const CrystalBack({super.key, this.onTap, this.tip});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 10),
        child: Center(
          child: GlassCircle(
              Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_right : CupertinoIcons.chevron_left,
              size: 38,
              tip: tip,
              onTap: onTap ?? () => Navigator.of(context).maybePop()),
        ),
      );
}

/// الزر الكبير: داكن ممتلئ، أو زجاجي ناعم.
class SoftButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool soft;
  final double height;
  final Color? color;
  const SoftButton(
      {super.key, required this.label, this.icon, this.onTap, this.soft = false, this.height = 54, this.color});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    final ink = soft ? cs.onSurface : (color != null ? Colors.white : (dark ? Colors.black : Colors.white));
    final r = BorderRadius.circular(height / 2);
    final faces = soft
        ? (dark
            ? [Colors.white.withValues(alpha: 0.16), Colors.white.withValues(alpha: 0.08)]
            : [Colors.white.withValues(alpha: 0.85), Colors.white.withValues(alpha: 0.62)])
        : color != null
            ? [color!.withValues(alpha: 0.95), color!.withValues(alpha: 0.82)]
            : (dark
                ? [const Color(0xFFF6F4EF).withValues(alpha: 0.95), const Color(0xFFE6E2DA).withValues(alpha: 0.88)]
                : [const Color(0xFF16305E).withValues(alpha: 0.95), kInk.withValues(alpha: 0.86)]);
    final edge = soft
        ? (dark ? Colors.white.withValues(alpha: 0.18) : Colors.white.withValues(alpha: 0.95))
        : Colors.white.withValues(alpha: dark ? 0.55 : 0.16);
    return Pulse(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: r,
          // الزر الملوّن له هالة بلونه، فيبدو بارزًا كأزرار الآيفون
          boxShadow: [
            BoxShadow(
                color: (!soft && color != null) ? color!.withValues(alpha: 0.38) : Colors.black.withValues(alpha: dark ? 0.25 : 0.10),
                blurRadius: (!soft && color != null) ? 22 : 16,
                offset: const Offset(0, 6))
          ],
        ),
        child: ClipRRect(
          borderRadius: r,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Material(
              color: Colors.transparent,
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: r,
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: faces),
                  border: Border.all(color: edge, width: 1),
                ),
                child: InkWell(
                  borderRadius: r,
                  // عند الضغط يتغيّر لون الزر بوضوح
                  splashColor: soft ? accentOf(context).withValues(alpha: 0.22) : Colors.white.withValues(alpha: 0.28),
                  highlightColor: soft ? accentOf(context).withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.12),
                  onTap: onTap == null
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          onTap!();
                        },
                  child: SizedBox(
                    height: height,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                        if (icon != null) ...[Icon(icon, color: ink, size: 21), const SizedBox(width: 8)],
                        Flexible(
                            child: Text(label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: ink))),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شريط تبويبات بعدسة تنزلق إلى المختار وتتبع الإصبع.
class LensTabs extends StatefulWidget {
  final List<String> items;
  final int selected;
  final ValueChanged<int> onChanged;
  const LensTabs({super.key, required this.items, required this.selected, required this.onChanged});
  @override
  State<LensTabs> createState() => _LensTabsState();
}

class _LensTabsState extends State<LensTabs> {
  int? _drag;
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final tone = accentOf(context);
    final idle = dark ? const Color(0xFFA7B6D1) : const Color(0xFF5F6B80);
    final n = widget.items.length;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final at = _drag ?? widget.selected;
    return Container(
      height: 42,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.07) : const Color(0x12000000),
        borderRadius: BorderRadius.circular(21),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / n;
        int idx(double dx) => ((rtl ? c.maxWidth - dx : dx) / w).floor().clamp(0, n - 1);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final i = idx(d.localPosition.dx);
            if (i != widget.selected) {
              HapticFeedback.selectionClick();
              widget.onChanged(i);
            }
          },
          onHorizontalDragStart: (d) => setState(() => _drag = idx(d.localPosition.dx)),
          onHorizontalDragUpdate: (d) {
            final i = idx(d.localPosition.dx);
            if (i != _drag) {
              HapticFeedback.selectionClick();
              setState(() => _drag = i);
            }
          },
          onHorizontalDragCancel: () => setState(() => _drag = null),
          onHorizontalDragEnd: (_) {
            final i = _drag;
            setState(() => _drag = null);
            if (i != null && i != widget.selected) widget.onChanged(i);
          },
          child: Stack(clipBehavior: Clip.none, children: [
            AnimatedPositionedDirectional(
              duration: Duration(milliseconds: _drag == null ? 340 : 150),
              curve: _drag == null ? Curves.easeOutBack : Curves.easeOut,
              start: at * w - (_drag == null ? 0 : 3),
              top: _drag == null ? 0 : -3,
              bottom: _drag == null ? 0 : -3,
              width: w + (_drag == null ? 0 : 6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: dark ? Colors.white.withValues(alpha: _drag == null ? 0.14 : 0.22) : Colors.white,
                  borderRadius: BorderRadius.circular(19),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: _drag == null ? 0.08 : 0.18),
                        blurRadius: _drag == null ? 8 : 16,
                        offset: const Offset(0, 3))
                  ],
                ),
              ),
            ),
            Row(children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(widget.items[i],
                          maxLines: 1,
                          style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: i == at ? FontWeight.w800 : FontWeight.w600,
                              color: i == at ? tone : idle)),
                    ),
                  ),
                ),
            ]),
          ]),
        );
      }),
    );
  }
}

/// الشريط السفلي الزجاجي: عدسة تنزلق بين الأماكن وتتبع الإصبع.
class NavBar extends StatefulWidget {
  final List<(IconData, String)> items;
  final int selected;
  final ValueChanged<int> onTap;
  const NavBar({super.key, required this.items, required this.selected, required this.onTap});
  @override
  State<NavBar> createState() => _NavBarState();
}

class _NavBarState extends State<NavBar> {
  int? _drag;
  double _dx = 0;
  bool _touch = false;

  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final idle = dark ? const Color(0xFFEDE7D8) : kInk;
    final tone = accentOf(context);
    final n = widget.items.length;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final live = _drag != null;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
        child: SizedBox(
          height: 66,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: Glass(radius: 33, tint: 0.8, child: const SizedBox.expand())),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                child: LayoutBuilder(builder: (context, c) {
                  final w = c.maxWidth / n;
                  double pos(double dx) => rtl ? c.maxWidth - dx : dx;
                  int at(double dx) => (pos(dx) / w).floor().clamp(0, n - 1);
                  const grow = 16.0;
                  final lw = live ? w + grow : w;
                  final start = live ? (_dx - lw / 2).clamp(-8.0, c.maxWidth - lw + 8.0) : widget.selected * w;
                  return GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onHorizontalDragStart: (d) => setState(() {
                      _touch = true;
                      _dx = pos(d.localPosition.dx);
                      _drag = at(d.localPosition.dx);
                    }),
                    onHorizontalDragUpdate: (d) {
                      final i = at(d.localPosition.dx);
                      if (i != _drag) HapticFeedback.selectionClick();
                      setState(() {
                        _dx = pos(d.localPosition.dx);
                        _drag = i;
                      });
                    },
                    onHorizontalDragCancel: () => setState(() {
                      _touch = false;
                      _drag = null;
                    }),
                    onHorizontalDragEnd: (_) {
                      final i = _drag;
                      setState(() {
                        _touch = false;
                        _drag = null;
                      });
                      if (i != null && i != widget.selected) widget.onTap(i);
                    },
                    child: Stack(clipBehavior: Clip.none, children: [
                      AnimatedPositionedDirectional(
                        duration: Duration(milliseconds: _touch ? 70 : (live ? 300 : 380)),
                        curve: _touch ? Curves.linear : (live ? Curves.easeOutCubic : Curves.easeOutBack),
                        start: start,
                        top: live ? -8 : 0,
                        bottom: live ? -8 : 0,
                        width: lw,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(end: live ? 1 : 0),
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOut,
                            builder: (_, t, __) => CustomPaint(painter: _DropPainter(t, dark)),
                          ),
                        ),
                      ),
                      Row(children: [
                        for (var i = 0; i < n; i++)
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(28),
                              splashColor: Colors.transparent,
                              highlightColor: Colors.transparent,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  _drag = i;
                                  _dx = (i + 0.5) * w;
                                });
                                Future.delayed(const Duration(milliseconds: 380), () {
                                  if (mounted && !_touch) setState(() => _drag = null);
                                });
                                widget.onTap(i);
                              },
                              child: AnimatedScale(
                                scale: live && _drag == i ? 1.14 : 1,
                                duration: const Duration(milliseconds: 180),
                                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Icon(widget.items[i].$1,
                                      size: 26,
                                      color: (live ? _drag == i : widget.selected == i) ? tone : idle),
                                  const SizedBox(height: 2),
                                  Text(widget.items[i].$2,
                                      maxLines: 1,
                                      style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: (live ? _drag == i : widget.selected == i)
                                              ? FontWeight.w800
                                              : FontWeight.w700,
                                          color: (live ? _drag == i : widget.selected == i) ? tone : idle)),
                                ]),
                              ),
                            ),
                          ),
                      ]),
                    ]),
                  );
                }),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DropPainter extends CustomPainter {
  final double t;
  final bool dark;
  const _DropPainter(this.t, this.dark);
  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.height / 2));
    if (t < 1) {
      canvas.drawRRect(
          rr, Paint()..color = (dark ? Colors.white : Colors.black).withValues(alpha: (dark ? 0.12 : 0.065) * (1 - t)));
    }
    if (t <= 0) return;
    canvas.drawRRect(
        rr.shift(const Offset(0, 5)),
        Paint()
          ..color = Colors.black.withValues(alpha: (dark ? 0.40 : 0.16) * t)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? [Colors.white.withValues(alpha: 0.30 * t), Colors.white.withValues(alpha: 0.12 * t)]
                : [Colors.white.withValues(alpha: 0.98 * t), Colors.white.withValues(alpha: 0.72 * t)],
          ).createShader(Offset.zero & s));
    canvas.drawRRect(
        rr.deflate(0.9),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..shader = SweepGradient(colors: [
            Colors.white.withValues(alpha: t),
            const Color(0xFF8FD0FF).withValues(alpha: 0.85 * t),
            Colors.white.withValues(alpha: t),
            const Color(0xFFFFB7DA).withValues(alpha: 0.75 * t),
            Colors.white.withValues(alpha: t),
            const Color(0xFFFFE19A).withValues(alpha: 0.85 * t),
            Colors.white.withValues(alpha: t),
          ]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(_DropPainter o) => o.t != t || o.dark != dark;
}

/// ألوان مربعات الأيقونات، نفس ألوان إعدادات الآيفون.
class IosColors {
  static const blue = Color(0xFF0A84FF);
  static const green = Color(0xFF34C759);
  static const orange = Color(0xFFFF9500);
  static const red = Color(0xFFFF3B30);
  static const purple = Color(0xFFAF52DE);
  static const indigo = Color(0xFF5856D6);
  static const teal = Color(0xFF30B0C7);
  static const gray = Color(0xFF8E8E93);
  static const pink = Color(0xFFFF2D55);
  static const yellow = Color(0xFFFFB800);
}

/// مربع أيقونة كإعدادات الآيفون: لون صافٍ وأيقونة بيضاء.
class IconSquare extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;
  const IconSquare(this.icon, {super.key, this.size = 30, this.color});
  @override
  Widget build(BuildContext context) {
    final c = color ?? IosColors.blue;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(c, Colors.white, 0.12)!, c],
        ),
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.6),
    );
  }
}

/// مجموعة بيضاء بزوايا مستديرة، وعنوانها فوقها.
class GroupCard extends StatelessWidget {
  final String? title;
  final String? footer;
  final List<Widget> children;
  const GroupCard({super.key, this.title, this.footer, required this.children});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final items = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(Divider(height: 1, thickness: 0.6, indent: 62, endIndent: 16, color: dark ? Colors.white10 : const Color(0x1A000000)));
      }
    }
    final muted = dark ? const Color(0xFFA7B6D1) : const Color(0xFF7A8499);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            child: Text(title!, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: muted)),
          ),
        Container(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
          clipBehavior: Clip.antiAlias,
          child: Column(children: items),
        ),
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Text(footer!, style: TextStyle(fontSize: 12.5, height: 1.6, color: muted)),
          ),
      ]),
    );
  }
}

class GroupTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color? color;
  const GroupTile(
      {super.key, required this.icon, required this.title, this.subtitle, this.trailing, this.onTap, this.color});
  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      leading: IconSquare(icon, color: color),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
      subtitle: subtitle == null ? null : Text(subtitle!, style: const TextStyle(fontSize: 12.5, height: 1.5)),
      trailing: trailing ??
          (onTap != null
              ? Icon(
                  Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right,
                  color: Theme.of(context).colorScheme.outline)
              : null),
    );
  }
}

/// رسالة قصيرة تطفو أسفل الشاشة.
void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg, textAlign: TextAlign.center),
      margin: const EdgeInsets.fromLTRB(40, 0, 40, 96),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      duration: const Duration(seconds: 2),
    ));
}

/// صفحة بعنوان كبير وزر رجوع دائري، على نسق صفحات التطبيق.
class KitPage extends StatelessWidget {
  final String title;
  final List<Widget>? actions;
  final Widget body;
  final bool back;
  final PreferredSizeWidget? bottom;
  final String? backTip;
  const KitPage(
      {super.key, required this.title, required this.body, this.actions, this.back = true, this.bottom, this.backTip});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leadingWidth: back ? 56 : 0,
          leading: back ? CrystalBack(tip: backTip) : null,
          title: Text(title, overflow: TextOverflow.ellipsis),
          actions: [...?actions, const SizedBox(width: 10)],
          bottom: bottom,
        ),
        body: body,
      );
}

/// خلفية الصفحات الرئيسية: أبيض يميل قليلًا إلى الأزرق من الأعلى.
class SoftBackdrop extends StatelessWidget {
  final Widget child;
  const SoftBackdrop({super.key, required this.child});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF0C1526), Color(0xFF05070C), Color(0xFF05070C)]
              : const [Color(0xFFDDE8FD), Color(0xFFF1F5FC), Color(0xFFF7F9FD)],
          stops: const [0, 0.45, 1],
        ),
      ),
      child: child,
    );
  }
}

/// خيار في قائمة الأزرار الزجاجية.
class GlassAction {
  final String key;
  final IconData icon;
  final String label;
  final bool danger;
  const GlassAction(this.key, this.icon, this.label, {this.danger = false});
}

/// قائمة زجاجية شفافة تدخل من اليمين بانتقال ناعم، وما خلفها يظهر مموّهًا.
/// تُستعمل لكل قوائم «المزيد» في التطبيق حتى تبقى كلها بشكل واحد.
Future<String?> showGlassActions(BuildContext context, {String? title, required List<GlassAction> items}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'close',
    barrierColor: Colors.black.withValues(alpha: isDark(context) ? 0.35 : 0.12),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, _, __) => _GlassActionsPanel(title: title, items: items),
    transitionBuilder: (ctx, anim, _, child) {
      final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8 * anim.value, sigmaY: 8 * anim.value),
        child: FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.45, 0), end: Offset.zero).animate(c),
            child: child,
          ),
        ),
      );
    },
  );
}

class _GlassActionsPanel extends StatelessWidget {
  final String? title;
  final List<GlassAction> items;
  const _GlassActionsPanel({this.title, required this.items});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const red = Color(0xFFB3261E);
    return SafeArea(
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 58, 12, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: Glass(
              radius: 26,
              tint: 0.85,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (title != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
                      child: Text(title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: cs.onSurfaceVariant)),
                    ),
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0 && items[i].danger)
                      Divider(height: 10, indent: 16, endIndent: 16, color: cs.outlineVariant.withValues(alpha: 0.5)),
                    InkWell(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop(items[i].key);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        child: Row(children: [
                          Icon(items[i].icon, size: 21, color: items[i].danger ? red : accentOf(context)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(items[i].label,
                                style: TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700, color: items[i].danger ? red : cs.onSurface)),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// تكبير النص وتصغيره بإصبعين (قرصة)، دون أن يتعطل التمرير بإصبع واحد.
class PinchToResize extends StatefulWidget {
  final Widget child;
  final double value, min, max;
  final ValueChanged<double> onChanged;
  final VoidCallback? onEnd;
  const PinchToResize(
      {super.key, required this.child, required this.value, required this.onChanged, this.onEnd, this.min = 14, this.max = 40});
  @override
  State<PinchToResize> createState() => _PinchToResizeState();
}

class _PinchToResizeState extends State<PinchToResize> {
  final _pts = <int, Offset>{};
  double? _startDist, _startValue;

  double get _dist {
    final p = _pts.values.toList();
    return (p[0] - p[1]).distance;
  }

  void _down(PointerDownEvent e) {
    _pts[e.pointer] = e.position;
    if (_pts.length == 2) {
      _startDist = _dist;
      _startValue = widget.value;
    }
  }

  void _move(PointerMoveEvent e) {
    if (!_pts.containsKey(e.pointer)) return;
    _pts[e.pointer] = e.position;
    if (_pts.length == 2 && _startDist != null && _startDist! > 20) {
      final v = (_startValue! * (_dist / _startDist!)).clamp(widget.min, widget.max).roundToDouble();
      if (v != widget.value) widget.onChanged(v);
    }
  }

  void _up(PointerEvent e) {
    _pts.remove(e.pointer);
    if (_pts.length < 2 && _startDist != null) {
      _startDist = null;
      widget.onEnd?.call();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _up,
        child: widget.child,
      );
}

/// صفحة رئيسية بعنوان كبير يصغر ويثبت أعلى الشاشة عند النزول، مثل تطبيقات آبل.
/// تحت العنوان شريط زجاجي شفاف يظهر ما خلفه مموّهًا.
class LargeTitleList extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Future<void> Function()? onRefresh;
  final List<Widget> children;
  const LargeTitleList({super.key, required this.title, required this.children, this.trailing, this.onRefresh});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 10, bottom: 130),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Text(title, style: TextStyle(fontSize: 32, height: 1.25, fontWeight: FontWeight.w800, color: cs.onSurface)),
            ),
            if (trailing != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: trailing!),
          ]),
        ),
        ...children,
      ],
    );
    return onRefresh == null ? list : RefreshIndicator(onRefresh: onRefresh!, edgeOffset: MediaQuery.paddingOf(context).top, child: list);
  }
}

/// خانة بحث مثل شريط Safari: رمادية شفافة بزوايا مستديرة.
class IosSearchField extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const IosSearchField({super.key, required this.hint, required this.onChanged});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: CupertinoSearchTextField(
          placeholder: hint,
          onChanged: onChanged,
          style: TextStyle(fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily, fontSize: 16, color: Theme.of(context).colorScheme.onSurface),
          placeholderStyle: TextStyle(fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily, fontSize: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
          borderRadius: BorderRadius.circular(14),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
        ),
      );
}

/// زر في شريط الأدوات السريع.
class QuickItem {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool active;
  final String? badge;
  const QuickItem(this.icon, this.label, this.onTap, {this.active = false, this.badge});
}

/// شريط زجاجي عائم قريب من الإبهام: كل الأدوات المهمة بضغطة واحدة، بأيقونة واسم.
class QuickBar extends StatelessWidget {
  final List<QuickItem> items;
  const QuickBar({super.key, required this.items});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final acc = accentOf(context);
    return Glass(
      radius: 26,
      tint: 0.82,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        child: Row(children: [
          for (final it in items)
            Expanded(
              child: _Pressable(
                onTap: it.onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: it.active ? acc.withValues(alpha: 0.14) : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Stack(clipBehavior: Clip.none, children: [
                      Icon(it.icon, size: 22, color: it.onTap == null ? cs.outline : (it.active ? acc : cs.onSurface)),
                      if (it.badge != null)
                        PositionedDirectional(
                          top: -6,
                          end: -12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(color: IosColors.red, borderRadius: BorderRadius.circular(9)),
                            child: Text(it.badge!, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                        ),
                    ]),
                    const SizedBox(height: 3),
                    Text(it.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.w700, color: it.active ? acc : cs.onSurfaceVariant)),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// ضغطة سلسة: يصغر العنصر قليلًا تحت الإصبع مع اهتزازة خفيفة.
class _Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const _Pressable({required this.child, this.onTap});
  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onTap!();
              },
        child: AnimatedScale(scale: _down ? 0.92 : 1, duration: const Duration(milliseconds: 120), curve: Curves.easeOut, child: widget.child),
      );
}

/// بلاطة سريعة في الصفحة الرئيسية: أيقونة ملوّنة واسم.
class QuickTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;
  const QuickTile({super.key, required this.icon, required this.color, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) => _Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(22)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IconSquare(icon, color: color, size: 38),
            const SizedBox(height: 8),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ]),
        ),
      );
}
