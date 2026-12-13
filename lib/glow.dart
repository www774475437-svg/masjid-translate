import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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

class _OrbPainter extends CustomPainter {
  final double t, amp;
  final bool active;
  _OrbPainter(this.t, this.amp, this.active);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final breathe = 0.5 + 0.5 * math.sin(t * 1.6);
    final r = size.width / 2 * (0.66 + 0.06 * breathe + 0.22 * amp);

    // هالة خارجية ناعمة
    canvas.drawCircle(
      c,
      r * 1.18,
      Paint()
        ..shader = RadialGradient(colors: [
          kAura[1].withValues(alpha: active ? 0.30 + 0.25 * amp : 0.14),
          kAura[3].withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: c, radius: r * 1.18))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.22),
    );

    final orb = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    canvas.save();
    canvas.clipPath(orb);
    // الأساس
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = SweepGradient(
            colors: [...kAura, kAura.first],
            transform: GradientRotation(t * 0.6),
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    // كتل لونية تسبح داخل الكرة
    final speed = 0.7 + 1.6 * amp;
    for (var i = 0; i < kAura.length; i++) {
      final ph = i * 1.37;
      final p = c +
          Offset(math.cos(t * speed * (0.8 + i * 0.13) + ph), math.sin(t * speed * (0.9 + i * 0.11) + ph * 1.3)) *
              (r * (0.42 + 0.12 * amp));
      canvas.drawCircle(
        p,
        r * (0.62 + 0.1 * math.sin(t * 2 + ph)),
        Paint()
          ..color = kAura[(i + 2) % kAura.length].withValues(alpha: 0.85)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.34),
      );
    }
    // لمعة زجاجية
    canvas.drawCircle(
      c + Offset(-r * 0.32, -r * 0.38),
      r * 0.55,
      Paint()
        ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c + Offset(-r * 0.32, -r * 0.38), radius: r * 0.55)),
    );
    canvas.restore();
    // حافة رقيقة
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Colors.white.withValues(alpha: 0.45));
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
      transform: GradientRotation(t * 0.9),
    ).createShader(rect);
    // التوهّج العريض
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 + 26 * amp
        ..shader = shader
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 16 + 22 * amp),
    );
    // الخط الواضح
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 + 2 * amp
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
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
    final shader = SweepGradient(colors: [...kAura, kAura.first], transform: GradientRotation(t * 0.8)).createShader(rect);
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
          Icon(Icons.bolt_rounded, color: Colors.white, size: size * 1.15),
          const SizedBox(width: 3),
          Text(label, style: TextStyle(color: Colors.white, fontSize: size, fontWeight: FontWeight.w900, height: 1.2)),
        ]),
      );
}
