import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// ألوان «الهالة»: أزرق ثم بنفسجي ثم وردي ثم برتقالي ثم فيروزي.
const kAura = <Color>[
  Color(0xFF4F8CFF),
  Color(0xFF7B61FF),
  Color(0xFFE0457B),
  Color(0xFFFF9F43),
  Color(0xFF22C3D6),
];

const kAuraGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [Color(0xFF2E6BE6), Color(0xFF4F8CFF), Color(0xFF7B61FF), Color(0xFFE0457B)],
);

/// ساعة تدور مع كل إطار، ومستوى صوت ناعم (يرتفع بسرعة وينخفض بهدوء).
mixin _Clock<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final Ticker _ticker;
  double time = 0; // بالثواني
  double amp = 0; // 0..1 بعد التنعيم
  Duration _last = Duration.zero;

  ValueListenable<double>? get levelSource;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final dt = (e - _last).inMicroseconds / 1e6;
      _last = e;
      time = e.inMicroseconds / 1e6;
      final target = (levelSource?.value ?? 0).clamp(0.0, 1.0);
      final k = target > amp ? 1 - math.exp(-dt * 14) : 1 - math.exp(-dt * 3.2);
      amp += (target - amp) * k;
      setState(() {});
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// كرة صوت حيّة بألوان متدرجة، تتنفّس وحدها وتنبض مع صوت المتكلم.
class VoiceOrb extends StatefulWidget {
  final double size;
  final ValueListenable<double>? level;
  final bool active;
  const VoiceOrb({super.key, this.size = 160, this.level, this.active = true});
  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with SingleTickerProviderStateMixin<VoiceOrb>, _Clock<VoiceOrb> {
  @override
  ValueListenable<double>? get levelSource => widget.level;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _OrbPainter(time, widget.active ? amp : 0, widget.active),
        ),
      );
}

/// كرة هادئة واضحة: دائرة زرقاء صافية بلمعة زجاجية، وخلفها هالة ناعمة،
/// وحلقات رقيقة تخرج منها وتتلاشى كلما تكلّم المتكلم. لا ألوان تدور ولا كتل تسبح.
class _OrbPainter extends CustomPainter {
  final double t, amp;
  final bool active;
  _OrbPainter(this.t, this.amp, this.active);

  static const _top = Color(0xFF6FA3FF);
  static const _bottom = Color(0xFF2E62D9);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final full = size.width / 2;
    final breathe = 0.5 + 0.5 * math.sin(t * 1.3);
    final r = full * (0.56 + 0.025 * breathe + 0.08 * amp);

    // هالة ناعمة في الخلف (أزرق مع لمسة بنفسجية خفيفة)
    canvas.drawCircle(
      c,
      full * 0.98,
      Paint()
        ..shader = RadialGradient(colors: [
          _top.withValues(alpha: active ? 0.30 + 0.22 * amp : 0.12),
          kAura[1].withValues(alpha: active ? 0.10 + 0.08 * amp : 0.04),
          kAura[1].withValues(alpha: 0),
        ], stops: const [0.35, 0.7, 1]).createShader(Rect.fromCircle(center: c, radius: full * 0.98)),
    );

    // حلقات تخرج من الكرة وتتلاشى، أسرع وأوضح مع الصوت
    if (active) {
      for (var i = 0; i < 3; i++) {
        final ph = ((t * (0.35 + 0.45 * amp)) + i / 3) % 1.0;
        final rr = r + (full - r) * ph;
        canvas.drawCircle(
          c,
          rr,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.0, full * 0.018)
            ..color = _top.withValues(alpha: (1 - ph) * (0.18 + 0.5 * amp)),
        );
      }
    }

    // الكرة نفسها: لون واحد متدرّج من الأعلى إلى الأسفل
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c + Offset(0, r * 0.10),
      r,
      Paint()
        ..color = _bottom.withValues(alpha: active ? 0.28 : 0.14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.18),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: active ? const [_top, _bottom] : const [Color(0xFF9DB4DA), Color(0xFF6F86B3)],
        ).createShader(rect),
    );
    // لمعة زجاجية في الأعلى
    final hl = Rect.fromCenter(center: c + Offset(0, -r * 0.42), width: r * 1.25, height: r * 0.72);
    canvas.drawOval(
      hl,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
        ).createShader(hl),
    );
    // حافة رقيقة
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, r * 0.03)
          ..color = Colors.white.withValues(alpha: 0.6));
  }

  @override
  bool shouldRepaint(_OrbPainter o) => o.t != t || o.amp != amp || o.active != active;
}

/// توهّج ملوّن يدور حول أطراف الشاشة أثناء الاستماع، ويقوى مع الصوت.
class EdgeGlow extends StatefulWidget {
  final bool active;
  final ValueListenable<double>? level;
  final double radius;
  const EdgeGlow({super.key, required this.active, this.level, this.radius = 46});
  @override
  State<EdgeGlow> createState() => _EdgeGlowState();
}

class _EdgeGlowState extends State<EdgeGlow> with SingleTickerProviderStateMixin<EdgeGlow>, _Clock<EdgeGlow> {
  @override
  ValueListenable<double>? get levelSource => widget.level;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedOpacity(
          opacity: widget.active ? 1 : 0,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOut,
          child: RepaintBoundary(
            child: CustomPaint(painter: _EdgePainter(time, amp, widget.radius), size: Size.infinite),
          ),
        ),
      );
}

class _EdgePainter extends CustomPainter {
  final double t, amp, radius;
  _EdgePainter(this.t, this.amp, this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect.deflate(1), Radius.circular(radius));
    final shader = SweepGradient(
      colors: [...kAura, kAura.first],
      transform: GradientRotation(t * 0.22),
    ).createShader(rect);
    // التوهّج العريض
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8 + 18 * amp
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.55 + 0.35 * amp)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18 + 18 * amp),
    );
    // الخط الواضح
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 + 1.5 * amp
        ..shader = shader
        ..color = Colors.white.withValues(alpha: 0.7)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
  }

  @override
  bool shouldRepaint(_EdgePainter o) => o.t != t || o.amp != amp;
}

/// إطار بحافة متدرجة تدور ببطء: للبطاقة التي يُقال كلامها الآن.
class AuraFrame extends StatefulWidget {
  final Widget child;
  final double radius;
  final ValueListenable<double>? level;
  final Color fill;
  const AuraFrame({super.key, required this.child, required this.fill, this.radius = 26, this.level});
  @override
  State<AuraFrame> createState() => _AuraFrameState();
}

class _AuraFrameState extends State<AuraFrame> with SingleTickerProviderStateMixin<AuraFrame>, _Clock<AuraFrame> {
  @override
  ValueListenable<double>? get levelSource => widget.level;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _FramePainter(time, amp, widget.radius, widget.fill),
        child: widget.child,
      );
}

class _FramePainter extends CustomPainter {
  final double t, amp, radius;
  final Color fill;
  _FramePainter(this.t, this.amp, this.radius, this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(radius));
    final shader = SweepGradient(colors: [...kAura, kAura.first], transform: GradientRotation(t * 0.2)).createShader(rect);
    canvas.drawRRect(
        rr,
        Paint()
          ..shader = shader
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 + 14 * amp)
          ..color = Colors.white.withValues(alpha: 0.5 + 0.4 * amp));
    canvas.drawRRect(rr, Paint()..color = fill);
    canvas.drawRRect(
        rr.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..shader = shader);
  }

  @override
  bool shouldRepaint(_FramePainter o) => o.t != t || o.amp != amp || o.fill != fill;
}

/// شارة «الأقوى» المتدرجة.
class ProBadge extends StatelessWidget {
  final String label;
  final double size;
  const ProBadge(this.label, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.75, vertical: size * 0.28),
        decoration: BoxDecoration(
          gradient: kAuraGradient,
          borderRadius: BorderRadius.circular(size),
          boxShadow: [BoxShadow(color: kAura[2].withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(CupertinoIcons.bolt_fill, color: Colors.white, size: size * 1.15),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w900, height: 1.2)),
        ]),
      );
}
