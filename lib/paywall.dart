import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'glow.dart';
import 'i18n.dart';
import 'kit.dart';
import 'pro.dart';

/// يفتح صفحة «المحرّك الأقوى». يعيد:
/// 'pro' = يستعمل الأقوى (مشترك أو بقي له وقت مجاني)، 'standard' = اختار العادي، null = أغلق.
Future<String?> openPaywall(BuildContext context, {bool welcome = false}) {
  HapticFeedback.lightImpact();
  return Navigator.of(context)
      .push<String>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PaywallPage(welcome: welcome)));
}

/// قبل اختيار المحرّك الأقوى: المشترك يمرّ مباشرة، وغيره يرى صفحة الاشتراك.
Future<bool> askPro(BuildContext context) async {
  // في الساعة المجانية يعمل مباشرة؛ صفحة الاشتراك بعد انتهائها فقط
  if (Pro.I.canUse) return true;
  return await openPaywall(context) == 'pro';
}

const kSite = 'https://www774475437-svg.github.io/masjid-translate/';

Future<void> _open(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {}
}

class PaywallPage extends StatefulWidget {
  /// تُفتح في آخر صفحات الترحيب.
  final bool welcome;
  const PaywallPage({super.key, this.welcome = false});
  @override
  State<PaywallPage> createState() => _PaywallPageState();
}

class _PaywallPageState extends State<PaywallPage> {
  final _demoLevel = ValueNotifier<double>(0.35);
  bool _wasSubscribed = Pro.I.subscribed;

  @override
  void initState() {
    super.initState();
    Pro.I.addListener(_onPro);
    Pro.I.connect();
    _wave();
  }

  /// كرة العرض تنبض كأن أحدًا يتكلم.
  Future<void> _wave() async {
    const beats = [0.7, 0.25, 0.9, 0.4, 0.15, 0.8, 0.55, 0.2, 0.95, 0.3];
    var i = 0;
    while (mounted) {
      _demoLevel.value = beats[i++ % beats.length];
      await Future.delayed(const Duration(milliseconds: 420));
    }
  }

  void _onPro() {
    if (!mounted) return;
    setState(() {});
    if (Pro.I.subscribed && !_wasSubscribed) {
      _wasSubscribed = true;
      HapticFeedback.heavyImpact();
      toast(context, t('proThanks'));
      Future.delayed(const Duration(milliseconds: 900), () {
        if (mounted) Navigator.of(context).pop('pro');
      });
    }
  }

  @override
  void dispose() {
    Pro.I.removeListener(_onPro);
    _demoLevel.dispose();
    super.dispose();
  }

  Future<void> _subscribe() async {
    if (Pro.I.subscribed) {
      Navigator.of(context).pop('pro');
      return;
    }
    final ok = await Pro.I.buy();
    if (!ok && mounted) toast(context, t('proUnavailable'));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    final pro = Pro.I;
    final muted = cs.onSurfaceVariant;
    return Scaffold(
      backgroundColor: dark ? Colors.black : Colors.white,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(children: [
              GlassCircle(CupertinoIcons.xmark, size: 40, tip: t('close'), onTap: () => Navigator.of(context).pop()),
              const Spacer(),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(24, 10, 24, 20), children: [
              Row(children: [
                Flexible(
                  child: Text(t('appName'),
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: cs.onSurface, height: 1.2)),
                ),
                const SizedBox(width: 10),
                ProBadge(t('proName')),
              ]),
              const SizedBox(height: 18),
              if (!pro.subscribed && pro.trialEligible) ...[
                _TrialPill(days: Pro.trialDays),
                const SizedBox(height: 12),
              ],
              Text(t('proTitle'),
                  style: TextStyle(fontSize: 33, fontWeight: FontWeight.w900, height: 1.28, color: cs.onSurface)),
              const SizedBox(height: 10),
              Text(t('proSub'), style: TextStyle(fontSize: 16.5, height: 1.65, color: muted, fontWeight: FontWeight.w500)),
              const SizedBox(height: 24),
              _Showcase(level: _demoLevel),
              const SizedBox(height: 20),
              _Features(),
              const SizedBox(height: 18),
              _PlanCard(price: pro.price, subscribed: pro.subscribed),
              if (!pro.subscribed && pro.hasFree) ...[
                const SizedBox(height: 12),
                _FreeChip(minutes: pro.freeLeftMin),
              ],
              const SizedBox(height: 16),
              Text(t('proLegal'),
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.6, color: muted)),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton(
                  onPressed: () => _open('${kSite}terms.html'),
                  child: Text(t('terms'), style: TextStyle(fontSize: 12.5, color: muted, decoration: TextDecoration.underline)),
                ),
                Text('·', style: TextStyle(color: muted)),
                TextButton(
                  onPressed: () => _open('${kSite}privacy.html'),
                  child: Text(t('privacy'), style: TextStyle(fontSize: 12.5, color: muted, decoration: TextDecoration.underline)),
                ),
              ]),
            ]),
          ),
          // الأزرار الثابتة في الأسفل
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
            child: Column(children: [
              _BigButton(
                label: pro.subscribed
                    ? t('proContinue')
                    : pro.trialEligible
                        ? t('proStartTrial', {'n': Pro.trialDays})
                        : t('proSubscribe', {'price': pro.price}),
                busy: pro.busy,
                onTap: _subscribe,
              ),
              if (!pro.subscribed && pro.hasFree)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(context).pop('pro');
                      },
                      icon: const Icon(CupertinoIcons.timer, size: 20),
                      label: Text(t('proTryFree', {'n': pro.freeLeftMin}),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: accentOf(context),
                        side: BorderSide(color: accentOf(context).withValues(alpha: 0.5), width: 1.4),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      ),
                    ),
                  ),
                ),
              if (!pro.subscribed && pro.trialEligible)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t('proThen', {'price': pro.price}),
                      style: TextStyle(fontSize: 12.5, color: muted, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 2),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton(
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    pro.restore();
                    toast(context, t('proRestoring'));
                  },
                  child: Text(t('proRestore'), style: TextStyle(color: muted, fontWeight: FontWeight.w700)),
                ),
                Text('·', style: TextStyle(color: muted)),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(pro.subscribed ? 'pro' : 'standard'),
                  child: Text(
                    pro.subscribed ? t('proContinue') : t('proUseStandard'),
                    style: TextStyle(color: accentOf(context), fontWeight: FontWeight.w800),
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// بطاقة العرض: كرة الصوت وجملة تُترجم.
class _Showcase extends StatelessWidget {
  final ValueNotifier<double> level;
  const _Showcase({required this.level});
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 250,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1A36), Color(0xFF12284F), Color(0xFF081226)],
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(children: [
        Positioned.fill(child: EdgeGlow(active: true, level: level, radius: 30)),
        Align(alignment: const Alignment(0, -0.55), child: VoiceOrb(size: 120, level: level)),
        Positioned(
          left: 16,
          right: 16,
          bottom: 16,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(t('proDemoSrc'),
                  textDirection: TextDirection.ltr,
                  textAlign: TextAlign.left,
                  style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.6), height: 1.4)),
              const SizedBox(height: 4),
              Text(t('proDemoDst'),
                  textAlign: I18n.rtl ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white, height: 1.45)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Features extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const items = [
      (CupertinoIcons.ear, 'proF1', 'proF1Sub', Color(0xFF2E6BE6)),
      (CupertinoIcons.book, 'proF2', 'proF2Sub', Color(0xFFE0457B)),
      (CupertinoIcons.waveform, 'proF3', 'proF3Sub', Color(0xFF7B61FF)),
      (CupertinoIcons.globe, 'proF4', 'proF4Sub', Color(0xFFF08A24)),
    ];
    final dark = isDark(context);
    final cs = Theme.of(context).colorScheme;
    Widget card((IconData, String, String, Color) f) => Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: dark ? const Color(0xFF111827) : const Color(0xFFF1F5FD),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [f.$4, Color.lerp(f.$4, Colors.white, 0.35)!],
                ),
              ),
              child: Icon(f.$1, color: Colors.white, size: 21),
            ),
            const SizedBox(height: 10),
            Text(t(f.$2), style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, height: 1.35, color: cs.onSurface)),
            const SizedBox(height: 3),
            Text(t(f.$3), style: TextStyle(fontSize: 12.5, height: 1.5, color: cs.onSurfaceVariant)),
          ]),
        );
    return Column(children: [
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: card(items[0])),
          const SizedBox(width: 12),
          Expanded(child: card(items[1])),
        ]),
      ),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: card(items[2])),
          const SizedBox(width: 12),
          Expanded(child: card(items[3])),
        ]),
      ),
    ]);
  }
}

class _PlanCard extends StatelessWidget {
  final String price;
  final bool subscribed;
  const _PlanCard({required this.price, required this.subscribed});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    return Container(
      padding: const EdgeInsets.all(1.8),
      decoration: BoxDecoration(gradient: kAuraGradient, borderRadius: BorderRadius.circular(24)),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(color: dark ? const Color(0xFF111113) : Colors.white, borderRadius: BorderRadius.circular(22.5)),
        child: Row(children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(shape: BoxShape.circle, gradient: kAuraGradient),
            child: const Icon(CupertinoIcons.checkmark, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(subscribed ? t('proActive') : t('proMonthly'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cs.onSurface)),
              const SizedBox(height: 2),
              Text(t('proCancelAny'), style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(price,
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: cs.onSurface)),
            Text(t('perMonth'), style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ]),
        ]),
      ),
    );
  }
}

class _FreeChip extends StatelessWidget {
  final int minutes;
  const _FreeChip({required this.minutes});
  @override
  Widget build(BuildContext context) {
    final a = accentOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(color: a.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        Icon(CupertinoIcons.gift_fill, color: a, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(t('proFreeLeft', {'n': minutes}),
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: a, height: 1.4)),
        ),
      ]),
    );
  }
}

/// الزر الأسود الكبير (أبيض في الوضع الليلي)، مثل صفحات المتاجر.
class _BigButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback onTap;
  const _BigButton({required this.label, required this.onTap, this.busy = false});
  @override
  Widget build(BuildContext context) {
    final dark = isDark(context);
    final bg = dark ? Colors.white : Colors.black;
    final fg = dark ? Colors.black : Colors.white;
    return Pulse(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(30),
        child: InkWell(
          borderRadius: BorderRadius.circular(30),
          onTap: busy
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  onTap();
                },
          child: SizedBox(
            height: 60,
            width: double.infinity,
            child: Center(
              child: busy
                  ? SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.6, color: fg))
                  : Text(label, style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ),
    );
  }
}

/// شارة «٧ أيام مجانًا» المتحركة بلمعة تمرّ عليها.
class _TrialPill extends StatefulWidget {
  final int days;
  const _TrialPill({required this.days});
  @override
  State<_TrialPill> createState() => _TrialPillState();
}

class _TrialPillState extends State<_TrialPill> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, child) => ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (r) => LinearGradient(
              begin: Alignment(-1.6 + 3.2 * _a.value, 0),
              end: Alignment(-0.9 + 3.2 * _a.value, 0),
              colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.55), Colors.white.withValues(alpha: 0)],
            ).createShader(r),
            child: child,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFF16A34A).withValues(alpha: 0.35)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(CupertinoIcons.gift_fill, size: 18, color: Color(0xFF15803D)),
              const SizedBox(width: 6),
              Text(t('trialPill', {'n': widget.days}),
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: Color(0xFF15803D))),
            ]),
          ),
        ),
      );
}
