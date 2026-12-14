import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bigscreen.dart';
import 'broadcast.dart';
import 'developer.dart';
import 'demo.dart';
import 'glow.dart';
import 'i18n.dart';
import 'kit.dart';
import 'lecture_extras.dart';
import 'lockscreen.dart';
import 'live_controller.dart';
import 'models.dart';
import 'more_features.dart';
import 'speaker.dart';
import 'paywall.dart';
import 'pro.dart';
import 'quran.dart';
import 'verse_ui.dart';
import 'settings.dart';
import 'translator.dart';

const kAppVersion = '1.6.2';

/// المحاضرات المحفوظة، أو محاضرات العرض عند التصوير.
Future<List<Session>> loadSessions(AppSettings st) async =>
    isDemo ? demoSessions(st.sourceLang, st.targetLang, I18n.ui) : await Store.list();

// ═══════════════════════════ الهيكل والشريط السفلي ═══════════════════════════

class RootShell extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onSettingsChanged;
  const RootShell({super.key, required this.settings, required this.onSettingsChanged});
  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  int _tab = 0;
  final _historyKey = GlobalKey<_HistoryTabState>();

  @override
  void initState() {
    super.initState();
    if (isDemo) {
      _tab = switch (kDemo) { 'history' => 1, 'settings' => 2, _ => 0 };
      WidgetsBinding.instance.addPostFrameCallback((_) => _demoRoute());
    }
  }

  /// لتصوير المتجر: يفتح الصفحة المطلوبة وحده.
  Future<void> _demoRoute() async {
    final st = widget.settings;
    switch (kDemo) {
      case 'live':
      case 'video':
        Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => LivePage(settings: st)));
      case 'session':
        final s = demoSessions(st.sourceLang, st.targetLang, I18n.ui).first;
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionPage(session: s, settings: st)));
      case 'langs':
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) pickLanguage(context, title: t('targetLangTitle'), current: st.targetLang, exclude: st.sourceLang);
    }
    if (kDemo != 'video' && kDemo != 'live') {
      await Future.delayed(const Duration(seconds: 3));
      demoMark('shown');
    }
  }

  void _go(int i) {
    setState(() => _tab = i);
    if (i == 1) _historyKey.currentState?.reload();
  }

  Future<void> _startLive() async {
    final st = widget.settings;
    // المحرّك الأقوى بعد انتهاء الساعة المجانية: صفحة الاشتراك أولًا
    if (st.wantsStrong && st.metered && !Pro.I.canUse) {
      final r = await openPaywall(context);
      if (!mounted || r == null) return;
      if (r == 'standard') {
        st.setStrong(false);
        await st.save();
        setState(() {});
      }
    }
    HapticFeedback.mediumImpact();
    final s = await Navigator.of(context).push<Session>(PageRouteBuilder(
      fullscreenDialog: true,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => LivePage(settings: widget.settings),
      transitionsBuilder: (_, anim, __, child) {
        final c = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(opacity: c, child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(c), child: child));
      },
    ));
    if (!mounted) return;
    _historyKey.currentState?.reload();
    if (s != null && s.segments.isNotEmpty) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => SessionPage(session: s, settings: widget.settings)));
      _historyKey.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: SoftBackdrop(child: IndexedStack(index: _tab, children: [
        StartTab(settings: widget.settings, onStart: _startLive, onOpenHistory: () => _go(1)),
        HistoryTab(key: _historyKey, settings: widget.settings),
        SettingsTab(settings: widget.settings, onChanged: () {
          widget.onSettingsChanged();
          setState(() {});
        }),
      ])),
      bottomNavigationBar: NavBar(
        selected: _tab,
        onTap: _go,
        items: [
          (CupertinoIcons.bubble_left_bubble_right_fill, t('tabTranslate')),
          (CupertinoIcons.clock_fill, t('tabHistory')),
          (CupertinoIcons.gear_alt_fill, t('tabSettings')),
        ],
      ),
    );
  }
}

/// عنوان كبير في أعلى الصفحات الرئيسية.
class BigTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const BigTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 16, 6),
        child: Row(children: [
          Expanded(
            child: Text(text,
                style: TextStyle(
                    fontSize: 32, fontWeight: FontWeight.w900, color: isDark(context) ? Colors.white : kInk)),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

// ═══════════════════════════ صفحة البدء ═══════════════════════════

class StartTab extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onStart;
  final VoidCallback onOpenHistory;
  const StartTab({super.key, required this.settings, required this.onStart, required this.onOpenHistory});
  @override
  State<StartTab> createState() => _StartTabState();
}

class _StartTabState extends State<StartTab> {
  Session? _last;

  @override
  void initState() {
    super.initState();
    Pro.I.addListener(_onPro);
    _load();
  }

  void _onPro() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    Pro.I.removeListener(_onPro);
    super.dispose();
  }

  Future<void> _load() async {
    final l = await loadSessions(widget.settings);
    if (mounted) setState(() => _last = l.isEmpty ? null : l.first);
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.settings;
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurfaceVariant;
    return LargeTitleList(
        title: t('appName'),
        onRefresh: _load,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
            child: Text(t('tagline'),
                style: TextStyle(fontSize: 15, color: muted, fontWeight: FontWeight.w600)),
          ),
          // البطاقة الرئيسية
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
              decoration: BoxDecoration(
                color: cs.surface,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: isDark(context) ? 0 : 0.05), blurRadius: 18, offset: const Offset(0, 6))
                ],
              ),
              child: Column(children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: Image.asset('assets/icon.png', width: 112, height: 112, filterQuality: FilterQuality.medium),
                ),
                const SizedBox(height: 18),
                // اتجاه الترجمة: اضغط على لغة لتغييرها، أو على السهم لتبديلهما
                LangPair(settings: st, onChanged: () => setState(() {})),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: SoftButton(label: t('start'), icon: CupertinoIcons.mic_fill, height: 60, color: accentOf(context), onTap: widget.onStart),
                ),
                const SizedBox(height: 12),
                Text(
                  t('startHint'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.6, color: muted),
                ),
              ]),
            ),
          ),
          // أهم الأماكن بضغطة واحدة
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Row(children: [
              Expanded(
                child: QuickTile(icon: CupertinoIcons.clock_fill, color: IosColors.indigo, label: t('qHistory'), onTap: widget.onOpenHistory),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickTile(
                  icon: CupertinoIcons.book_fill,
                  color: IosColors.green,
                  label: t('qLibrary'),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LibraryPage())),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: QuickTile(
                  icon: CupertinoIcons.tray_arrow_down_fill,
                  color: IosColors.purple,
                  label: t('qFile'),
                  onTap: () async {
                    final s = await importRecording(context, st);
                    if (s == null || !context.mounted) return;
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SessionPage(session: s, settings: st)));
                    _load();
                  },
                ),
              ),
            ]),
          ),
          EngineChoice(settings: st, onChanged: () => setState(() {})),
          if (_last != null)
            GroupCard(title: t('lastLecture'), children: [
              GroupTile(
                icon: _last!.hasAudio ? CupertinoIcons.waveform : CupertinoIcons.text_alignright,
                title: _last!.title,
                subtitle: '${fmtDuration(_last!.durationMs)} • ${t('sentences', {'n': _last!.segments.length})}',
                onTap: () async {
                  await Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => SessionPage(session: _last!, settings: widget.settings)));
                  _load();
                },
              ),
              GroupTile(icon: CupertinoIcons.clock_fill, color: IosColors.indigo, title: t('allLectures'), onTap: widget.onOpenHistory),
            ]),
        ]);
  }
}

/// اللغتان: لغة المحاضر ← لغة الترجمة. الضغط على أي منهما يفتح قائمة اللغات،
/// والضغط على السهم بينهما يبدّلهما.
class LangPair extends StatelessWidget {
  final AppSettings settings;
  final VoidCallback onChanged;
  final bool compact;
  const LangPair({super.key, required this.settings, required this.onChanged, this.compact = false});

  Future<void> _pick(BuildContext context, bool source) async {
    final cur = source ? settings.sourceLang : settings.targetLang;
    final other = source ? settings.targetLang : settings.sourceLang;
    final v = await pickLanguage(context, title: source ? t('sourceLangTitle') : t('targetLangTitle'), current: cur, exclude: other);
    if (v == null || v == cur) return;
    if (source) {
      settings.sourceLang = v;
    } else {
      settings.targetLang = v;
    }
    await settings.save();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final tone = accentOf(context);
    Widget chip(SourceLang l, bool source) => Expanded(
          child: Pulse(
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(18),
              elevation: 0,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  HapticFeedback.selectionClick();
                  _pick(context, source);
                },
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: compact ? 8 : 11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6, offset: const Offset(0, 2))],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (!compact)
                      Text(source ? t('speaker') : t('translation'),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Flexible(
                        child: Text(langLabel(l),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: compact ? 13.5 : 15)),
                      ),
                      const SizedBox(width: 2),
                      Icon(CupertinoIcons.chevron_down, size: 18, color: tone),
                    ]),
                  ]),
                ),
              ),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
          color: isDark(context) ? Colors.white10 : const Color(0x0F000000), borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        chip(settings.lang, true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: GlassCircle(CupertinoIcons.arrow_right_arrow_left, size: compact ? 34 : 40, color: tone, tip: t('swapLangs'), onTap: () async {
            settings.swap();
            await settings.save();
            onChanged();
          }),
        ),
        chip(settings.target, false),
      ]),
    );
  }
}

/// قائمة اللغات مع بحث.
Future<String?> pickLanguage(BuildContext context,
    {required String title, required String current, String? exclude}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _LangSheet(title: title, current: current, exclude: exclude),
  );
}

class _LangSheet extends StatefulWidget {
  final String title, current;
  final String? exclude;
  const _LangSheet({required this.title, required this.current, this.exclude});
  @override
  State<_LangSheet> createState() => _LangSheetState();
}

class _LangSheetState extends State<_LangSheet> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final q = _q.trim().toLowerCase();
    final list = sourceLangs
        .where((l) => l.code != widget.exclude)
        .where((l) => q.isEmpty || l.nameAr.contains(_q.trim()) || l.native.toLowerCase().contains(q) || l.englishName.toLowerCase().contains(q))
        .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
            child: Glass(
              radius: 30,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(height: 10),
                Container(width: 38, height: 5, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(3))),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _q = v),
                    decoration: InputDecoration(
                      hintText: t('searchLang'),
                      prefixIcon: const Icon(CupertinoIcons.search),
                      filled: true,
                      fillColor: cs.surface,
                      contentPadding: EdgeInsets.zero,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 10),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final l = list[i];
                      final on = l.code == widget.current;
                      return ListTile(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.pop(context, l.code);
                        },
                        leading: Container(
                          width: 36,
                          height: 36,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: accentOf(context).withValues(alpha: on ? 0.22 : 0.10),
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(l.code.toUpperCase(),
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w900, color: accentOf(context))),
                        ),
                        title: Text(langLabel(l), style: TextStyle(fontWeight: on ? FontWeight.w900 : FontWeight.w700)),
                        subtitle: Text(I18n.ui == 'ar' ? l.native : l.nameAr, style: const TextStyle(fontSize: 12.5)),
                        trailing: on ? Icon(CupertinoIcons.check_mark_circled_solid, color: accentOf(context)) : null,
                      );
                    },
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════ المحاضرة المباشرة ═══════════════════════════

class LivePage extends StatefulWidget {
  final AppSettings settings;
  const LivePage({super.key, required this.settings});
  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  late final LiveController _c = LiveController(widget.settings);
  late final Broadcaster _b = Broadcaster(_c, widget.settings);
  late final LockScreenText _lock = LockScreenText(_c, widget.settings);
  late final Speaker _voice = Speaker(_c);
  bool _wasOffline = false;

  Future<void> _toggleVoice() async {
    if (_voice.on) {
      await _voice.stop();
    } else {
      _voice.start();
      toast(context, t('voiceHint'));
    }
    st.speak = _voice.on;
    st.save();
    if (mounted) setState(() {});
  }

  // ignore: unused_element
  Future<void> _tools() async {
    final v = await showGlassActions(context, items: [
      GlassAction('big', CupertinoIcons.tv, t('bigScreen')),
      GlassAction('voice', _voice.on ? CupertinoIcons.speaker_slash_fill : CupertinoIcons.headphones, _voice.on ? t('voiceOff') : t('voiceOn')),
    ]);
    if (!mounted) return;
    if (v == 'big') {
      Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => BigScreenPage(c: _c, settings: st)));
    } else if (v == 'voice') {
      if (_voice.on) {
        await _voice.stop();
      } else {
        _voice.start();
        toast(context, t('voiceHint'));
      }
      st.speak = _voice.on;
      st.save();
      setState(() {});
    }
  }
  final _scroll = ScrollController();
  bool _preparing = true;
  bool _follow = true; // ينزل تلقائيًا مع الجديد ما لم يصعد المستخدم

  AppSettings get st => widget.settings;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final atEnd = _scroll.position.maxScrollExtent - _scroll.offset < 80;
      if (atEnd != _follow) setState(() => _follow = atEnd);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  void _onChange() {
    if (!mounted) return;
    if (_wasOffline && !_c.offline) toast(context, t('backOnline'));
    _wasOffline = _c.offline;
    setState(() {});
    if (_follow) WidgetsBinding.instance.addPostFrameCallback((_) => _toEnd());
  }

  void _toEnd() {
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    }
  }

  Future<void> _start() async {
    try {
      // الترجمة الفورية تعمل على الجهاز، فنتأكد من ملفها أولًا
      if (!isDemo && !await Translator.isModelReady(st.lang, st.target)) {
        if (mounted) toast(context, t('downloadingModel'));
        await Translator.downloadModels(st.lang, st.target);
      }
    } catch (_) {
      if (mounted) toast(context, t('downloadFailed'));
    }
    if (!mounted) return;
    setState(() => _preparing = false);
    await _c.start();
    if (!isDemo) _lock.start();
    if (!isDemo && st.speak) _voice.start();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await _b.stop();
    await _lock.stop();
    final s = await _c.stop();
    if (mounted) Navigator.of(context).pop(s);
  }

  Future<void> _confirmLeave() async {
    if (!_c.running) {
      Navigator.of(context).pop(_c.session);
      return;
    }
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ConfirmSheet(
        title: t('finishQ'),
        body: t('finishBody'),
        yes: t('finishSave'),
        no: t('keepListening'),
      ),
    );
    if (ok == true) await _finish();
  }

  void _font(double delta) {
    st.fontSize = (st.fontSize + delta).clamp(14, 40).toDouble();
    st.save();
    setState(() {});
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    _b.dispose();
    _voice.dispose();
    _lock.stop();
    if (_c.running) _c.stop();
    _c.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final segs = _c.session?.segments ?? const <Segment>[];
    final hasPending = _c.pendingSrc.isNotEmpty;
    final empty = segs.isEmpty && !hasPending;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        body: Stack(children: [
          // الترجمة
          Positioned.fill(
            // قرصة بإصبعين تكبّر النص أو تصغّره
            child: PinchToResize(
              value: st.fontSize,
              onChanged: (v) => setState(() => st.fontSize = v),
              onEnd: () => st.save(),
              child: empty
                ? _ListeningEmpty(preparing: _preparing, paused: _c.paused, error: _c.error, level: _c.level)
                : ListView.builder(
                    controller: _scroll,
                    padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 96, 16, 270),
                    itemCount: segs.length + (hasPending ? 1 : 0),
                    itemBuilder: (_, i) {
                      if (i == segs.length) {
                        return _LiveCard(
                          ar: _c.pendingAr,
                          src: _c.pendingSrc,
                          fontSize: st.fontSize,
                          showSrc: st.showSrcLive,
                          rtlOut: st.target.rtl,
                          rtlSrc: st.lang.rtl,
                          current: true,
                          level: _c.level,
                        );
                      }
                      final s = segs[i];
                      final age = segs.length - i;
                      return _LiveCard(
                        ar: s.ar,
                        src: s.src,
                        q: s.q,
                        arabicTarget: st.target.code == 'ar',
                        fontSize: st.fontSize,
                        showSrc: st.showSrcLive,
                        rtlOut: st.target.rtl,
                        rtlSrc: st.lang.rtl,
                        faded: age > 3 && hasPending,
                      );
                    },
                  ),
            ),
          ),
          // تلاشٍ ناعم خلف الشريط العلوي وخلف الأزرار السفلية، حتى لا يختلط النص بهما
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: MediaQuery.paddingOf(context).top + 104,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.8, 1],
                    colors: [
                      Theme.of(context).scaffoldBackgroundColor,
                      Theme.of(context).scaffoldBackgroundColor,
                      Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Container(
                height: MediaQuery.paddingOf(context).bottom + 190,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    stops: const [0, 0.6, 1],
                    colors: [
                      Theme.of(context).scaffoldBackgroundColor,
                      Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.9),
                      Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // الشريط العلوي
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                child: Row(children: [
                  GlassCircle(CupertinoIcons.xmark, size: 40, tip: t('finish'), onTap: _confirmLeave),
                  const Spacer(),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    _LiveStatus(c: _c, preparing: _preparing),
                    const SizedBox(height: 6),
                    Text('${langLabel(st.lang)}  ${I18n.rtl ? '←' : '→'}  ${langLabel(st.target)}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                  const Spacer(),
                  const SizedBox(width: 40),
                ]),
              ),
            ),
          ),
          // بطاقة انقطاع الإنترنت: تظهر فقط حين ينتقل التطبيق فعلًا إلى محرّك الهاتف
          if (_c.offline)
            Positioned(
              top: MediaQuery.paddingOf(context).top + 100,
              left: 16,
              right: 16,
              child: Glass(
                radius: 22,
                tint: 0.9,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Row(children: [
                    const IconSquare(CupertinoIcons.wifi_slash, color: IosColors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t('offlineTitle'), style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(t('offlineBody'),
                            style: TextStyle(fontSize: 12.5, height: 1.45, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          // زر النزول إلى الأحدث
          if (!_follow && !empty)
            Positioned(
              bottom: MediaQuery.paddingOf(context).bottom + 218,
              left: 0,
              right: 0,
              child: Center(
                child: Pulse(
                  child: Glass(
                    radius: 20,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        setState(() => _follow = true);
                        _toEnd();
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(CupertinoIcons.arrow_down, size: 18),
                          const SizedBox(width: 6),
                          Text(t('latest'), style: TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // توهّج ملوّن حول أطراف الشاشة أثناء الاستماع، يقوى مع صوت المتكلم
          Positioned.fill(
            child: EdgeGlow(active: _c.running && !_c.paused && !_preparing, level: _c.level),
          ),
          // كرة صوت صغيرة فوق الأزرار حين تظهر الترجمة
          if (!empty)
            Positioned(
              left: 0,
              right: 0,
              bottom: MediaQuery.paddingOf(context).bottom + 154,
              child: IgnorePointer(
                child: Center(child: VoiceOrb(size: 52, level: _c.level, active: _c.running && !_c.paused)),
              ),
            ),
          // الأزرار السفلية
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  // كل الأدوات قرب الإبهام: بث، صوت، شاشة كبيرة، حجم الخط
                  AnimatedBuilder(
                    animation: _b,
                    builder: (context, _) => QuickBar(items: [
                      QuickItem(CupertinoIcons.antenna_radiowaves_left_right, t('qLive'), () => showBroadcastSheet(context, _b),
                          active: _b.on, badge: _b.on ? '${_b.viewers}' : null),
                      QuickItem(_voice.on ? CupertinoIcons.speaker_2_fill : CupertinoIcons.headphones, t('qVoice'), _toggleVoice, active: _voice.on),
                      QuickItem(CupertinoIcons.tv, t('qScreen'), () {
                        Navigator.of(context)
                            .push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => BigScreenPage(c: _c, settings: st)));
                      }),
                      QuickItem(CupertinoIcons.textformat_size, 'A−', st.fontSize > 14 ? () => _font(-2) : null),
                      QuickItem(CupertinoIcons.textformat_size, 'A+', st.fontSize < 40 ? () => _font(2) : null),
                    ]),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                  Expanded(
                    child: SoftButton(
                      soft: true,
                      label: _c.paused ? t('resume') : t('pause'),
                      icon: _c.paused ? CupertinoIcons.play_fill : CupertinoIcons.pause_fill,
                      onTap: _c.running ? _c.togglePause : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SoftButton(
                      label: t('finishSave'),
                      icon: CupertinoIcons.stop_fill,
                      color: IosColors.red,
                      onTap: _c.running ? _finish : null,
                    ),
                  ),
                ]),
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _LiveCard extends StatelessWidget {
  final String ar, src;
  final double fontSize;
  final bool showSrc, current, faded;
  final bool rtlOut, rtlSrc;
  final List<int>? q; // الآية التي قرأها المحاضر إن وُجدت
  final bool arabicTarget;
  final ValueListenable<double>? level;
  const _LiveCard(
      {required this.ar,
      this.level,
      required this.src,
      required this.fontSize,
      required this.showSrc,
      this.q,
      this.arabicTarget = true,
      this.rtlOut = true,
      this.rtlSrc = false,
      this.current = false,
      this.faded = false});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = isDark(context);
    final waiting = ar.isEmpty || ar == '…';
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (current)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: accentOf(context).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(8)),
                  child: Text(t('nowSpeaking'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: accentOf(context))),
                ),
              ]),
            ),
          if (waiting)
            _Dots(color: accentOf(context))
          else
            // النص يكبر كلمة بكلمة بلا وميض ولا تداخل: يتمدد الإطار بنعومة فقط
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: double.infinity,
                child: Text(
                ar,
                textAlign: rtlOut ? TextAlign.right : TextAlign.left,
                textDirection: rtlOut ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(
                  fontFamily: fontFor(ar),
                  fontSize: fontSize,
                  height: 1.65,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
              ),
              ),
            ),
          if ((showSrc || current) && src.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(src,
                textAlign: rtlSrc ? TextAlign.right : TextAlign.left,
                textDirection: rtlSrc ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(fontFamily: fontFor(src), fontSize: math.max(13, fontSize * 0.58), height: 1.5, color: cs.onSurfaceVariant)),
          ],
          if (q != null) VerseBlock(q: q!, arabicTarget: arabicTarget, fontSize: fontSize),
        ]);
    const pad = EdgeInsets.fromLTRB(18, 14, 18, 14);
    if (current) {
      // ما يُقال الآن: إطار بألوان متدرجة يدور وينبض مع الصوت
      return Padding(
        padding: const EdgeInsets.only(bottom: 10, top: 4),
        child: AuraFrame(fill: cs.surface, radius: 24, level: level, child: Padding(padding: pad, child: content)),
      );
    }
    return AnimatedOpacity(
      opacity: faded ? 0.72 : 1,
      duration: const Duration(milliseconds: 400),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: pad,
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: dark ? 0 : 0.04), blurRadius: 14, offset: const Offset(0, 4))
          ],
        ),
        child: content,
      ),
    );
  }
}

/// ثلاث نقاط تتنفّس: الترجمة في الطريق.
class _Dots extends StatefulWidget {
  final Color color;
  const _Dots({required this.color});
  @override
  State<_Dots> createState() => _DotsState();
}

class _DotsState extends State<_Dots> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 26,
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, __) => Row(mainAxisAlignment: MainAxisAlignment.start, children: [
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color.withValues(
                      alpha: 0.25 + 0.75 * (0.5 + 0.5 * math.sin((_a.value * 2 * math.pi) - i * 0.9))),
                ),
              ),
          ]),
        ),
      );
}

class _LiveStatus extends StatefulWidget {
  final LiveController c;
  final bool preparing;
  const _LiveStatus({required this.c, required this.preparing});
  @override
  State<_LiveStatus> createState() => _LiveStatusState();
}

class _LiveStatusState extends State<_LiveStatus> with SingleTickerProviderStateMixin {
  late final AnimationController _blink =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final label = widget.preparing
        ? t('preparing')
        : c.paused
            ? t('paused')
            : t('live');
    final dot = c.paused || widget.preparing ? const Color(0xFF9E9E9E) : const Color(0xFFE5484D);
    return Glass(
      radius: 22,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          FadeTransition(
            opacity: c.paused ? const AlwaysStoppedAnimation<double>(1.0) : Tween(begin: 0.35, end: 1.0).animate(_blink),
            child: Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          ),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          if (!widget.preparing) ...[
            const SizedBox(width: 10),
            Text(fmtDuration(c.elapsedMs),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ]),
      ),
    );
  }
}

class _TextSizeButton extends StatelessWidget {
  final VoidCallback onSmaller, onBigger;
  final double value;
  const _TextSizeButton({required this.onSmaller, required this.onBigger, required this.value});
  @override
  Widget build(BuildContext context) => Glass(
        radius: 22,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          InkWell(
            customBorder: const CircleBorder(),
            onTap: onSmaller,
            child: Padding(padding: EdgeInsets.all(10), child: Text(t('letter'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900))),
          ),
          Container(width: 1, height: 18, color: Theme.of(context).dividerColor),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: onBigger,
            child: Padding(padding: EdgeInsets.all(8), child: Text(t('letter'), style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900))),
          ),
        ]),
      );
}

class _ListeningEmpty extends StatefulWidget {
  final bool preparing, paused;
  final String? error;
  final ValueListenable<double>? level;
  const _ListeningEmpty({required this.preparing, required this.paused, this.error, this.level});
  @override
  State<_ListeningEmpty> createState() => _ListeningEmptyState();
}

class _ListeningEmptyState extends State<_ListeningEmpty> {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          // كرة الصوت: تتنفّس وتنبض مع صوت المتكلم
          SizedBox(
            width: 190,
            height: 190,
            child: Stack(alignment: Alignment.center, children: [
              VoiceOrb(size: 190, level: widget.level, active: !widget.paused && !widget.preparing),
              if (widget.paused) Icon(CupertinoIcons.pause_fill, color: accentOf(context), size: 44),
            ]),
          ),
          const SizedBox(height: 18),
          Text(
            widget.error ??
                (widget.preparing
                    ? t('preparing')
                    : widget.paused
                        ? t('pausedTitle')
                        : t('listening')),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: widget.error != null ? cs.error : cs.onSurface),
          ),
          const SizedBox(height: 6),
          Text(t('willAppear'),
              textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.6, color: cs.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class _ConfirmSheet extends StatelessWidget {
  final String title, body, yes, no;
  final bool danger;
  const _ConfirmSheet({required this.title, required this.body, required this.yes, required this.no, this.danger = false});
  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Glass(
            radius: 30,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
                const SizedBox(height: 8),
                Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, height: 1.6, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: SoftButton(
                      label: yes,
                      color: danger ? const Color(0xFFB3261E) : null,
                      onTap: () => Navigator.pop(context, true)),
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: SoftButton(soft: true, label: no, onTap: () => Navigator.pop(context, false))),
              ]),
            ),
          ),
        ),
      );
}

Future<bool> confirm(BuildContext context,
    {required String title, required String body, required String yes, bool danger = false}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => _ConfirmSheet(title: title, body: body, yes: yes, no: t('cancel'), danger: danger),
  );
  return ok == true;
}

// ═══════════════════════════ السجل ═══════════════════════════

class HistoryTab extends StatefulWidget {
  final AppSettings settings;
  const HistoryTab({super.key, required this.settings});
  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  List<Session> _all = [];
  String _q = '';
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    final l = await loadSessions(widget.settings);
    if (mounted) {
      setState(() {
        _all = l;
        _loaded = true;
      });
    }
  }

  String _group(DateTime d) {
    final now = DateTime.now();
    final day = DateTime(d.year, d.month, d.day);
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return t('today');
    if (diff == 1) return t('yesterday');
    if (diff < 7) return t('thisWeek');
    return '${d.year}/${d.month.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    bool has(String x) => x.toLowerCase().contains(q);
    // المحاضرات التي يطابق عنوانها أو معلوماتها (الشيخ، المسجد، المكان، الملاحظات)
    final shown = q.isEmpty
        ? _all
        : _all
            .where((s) => has(s.title) || has(s.sheikh) || has(s.mosque) || has(s.place) || has(s.notes) || has(s.summary))
            .toList();
    // والجمل المطابقة من داخل كل المحاضرات
    final hits = <(Session, int)>[];
    if (q.length >= 2) {
      for (final s in _all) {
        for (var i = 0; i < s.segments.length && hits.length < 80; i++) {
          final e = s.segments[i];
          if (has(e.ar) || has(e.src)) hits.add((s, i));
        }
      }
    }
    final groups = <String, List<Session>>{};
    for (final s in shown) {
      groups.putIfAbsent(_group(s.created), () => []).add(s);
    }
    final cs = Theme.of(context).colorScheme;
    return LargeTitleList(
        title: t('tabHistory'),
        onRefresh: reload,
        trailing: _all.isEmpty
            ? null
            : Text(t('lectures', {'n': _all.length}),
                style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant, fontWeight: FontWeight.w700)),
        children: [
          IosSearchField(hint: t('searchHistory'), onChanged: (v) => setState(() => _q = v)),
          // إحصائياتك: كم محاضرة، كم ساعة، كم جملة
          if (_all.isNotEmpty && q.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
              child: Row(children: [
                for (final (icon, color, value, label) in [
                  (CupertinoIcons.waveform, IosColors.blue, '${_all.length}', t('statLectures')),
                  (CupertinoIcons.clock_fill, IosColors.indigo,
                      fmtDuration(_all.fold<int>(0, (a, s) => a + s.durationMs)), t('statTime')),
                  (CupertinoIcons.text_quote, IosColors.green,
                      '${_all.fold<int>(0, (a, s) => a + s.segments.length)}', t('statSentences')),
                ]) ...[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                      decoration: BoxDecoration(color: cs.surface, borderRadius: BorderRadius.circular(22)),
                      child: Column(children: [
                        IconSquare(icon, color: color, size: 32),
                        const SizedBox(height: 8),
                        Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                        Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                      ]),
                    ),
                  ),
                  if (label != t('statSentences')) const SizedBox(width: 10),
                ],
              ]),
            ),
          if (_loaded && _all.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 70, 32, 0),
              child: Column(children: [
                Icon(CupertinoIcons.clock_fill, size: 64, color: cs.outline),
                const SizedBox(height: 14),
                Text(t('noLectures'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(t('noLecturesSub'),
                    textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.6)),
              ]),
            )
          else if (shown.isEmpty && hits.isEmpty && q.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 50),
              child: Center(child: Text(t('noResults', {'q': _q.trim()}), style: TextStyle(color: cs.onSurfaceVariant))),
            ),
          if (hits.isNotEmpty)
            GroupCard(title: t('sentenceHits', {'n': hits.length}), children: [
              for (final (hs, hi) in hits)
                _HitTile(
                  session: hs,
                  index: hi,
                  query: _q.trim(),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => SessionPage(session: hs, settings: widget.settings, jumpTo: hi)));
                    reload();
                  },
                ),
            ]),
          for (final e in groups.entries)
            GroupCard(title: e.key, children: [
              for (final s in e.value)
                GroupTile(
                  icon: s.hasAudio ? CupertinoIcons.waveform : CupertinoIcons.text_alignright,
                  title: s.title,
                  subtitle: [
                    if (s.sheikh.isNotEmpty) s.sheikh,
                    if (s.mosque.isNotEmpty) s.mosque,
                    fmtDate(s.created),
                    fmtDuration(s.durationMs),
                  ].join('  •  '),
                  onTap: () async {
                    await Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => SessionPage(session: s, settings: widget.settings)));
                    reload();
                  },
                ),
            ]),
        ]);
  }
}

/// جملة وُجدت في البحث: نصها مع إبراز الكلمة، واسم المحاضرة وتاريخها.
class _HitTile extends StatelessWidget {
  final Session session;
  final int index;
  final String query;
  final VoidCallback onTap;
  const _HitTile({required this.session, required this.index, required this.query, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final e = session.segments[index];
    final text = e.ar.toLowerCase().contains(query.toLowerCase()) || e.src.isEmpty ? e.ar : e.src;
    final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    final lo = text.toLowerCase().indexOf(query.toLowerCase());
    final acc = accentOf(context);
    final base = TextStyle(fontSize: 14.5, height: 1.55, fontWeight: FontWeight.w600, color: cs.onSurface);
    return InkWell(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconSquare(CupertinoIcons.text_quote, color: IosColors.indigo),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(
                lo < 0
                    ? TextSpan(text: text)
                    : TextSpan(children: [
                        TextSpan(text: text.substring(0, lo)),
                        TextSpan(
                            text: text.substring(lo, lo + query.length),
                            style: TextStyle(color: acc, fontWeight: FontWeight.w800, backgroundColor: acc.withValues(alpha: 0.12))),
                        TextSpan(text: text.substring(lo + query.length)),
                      ]),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                style: base,
              ),
              const SizedBox(height: 4),
              Text('${session.title}  •  ${fmtDate(session.created)}${session.sheikh.isNotEmpty ? '  •  ${session.sheikh}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ═══════════════════════════ صفحة محاضرة محفوظة ═══════════════════════════

class SessionPage extends StatefulWidget {
  final Session session;
  final AppSettings settings;
  final int? jumpTo; // رقم الجملة التي نصل إليها من البحث
  const SessionPage({super.key, required this.session, required this.settings, this.jumpTo});
  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final _player = AudioPlayer();
  bool _audioReady = false;
  int _view = 0; // 0 معًا، 1 الترجمة، 2 الأصل، 3 المعلَّمة
  int? _playing; // الجملة التي يُشغَّل صوتها

  Session get s => widget.session;
  SourceLang get srcLang => langOf(s.sourceLang);
  SourceLang get tgtLang => langOf(s.targetLang);
  String get srcName => langLabel(srcLang);
  File? _audio;

  final _scroll = ScrollController();
  final _jumpKey = GlobalKey();
  int? _glow;

  @override
  void initState() {
    super.initState();
    _initAudio();
    _initQuran();
    if (widget.jumpTo != null) {
      _glow = widget.jumpTo;
      WidgetsBinding.instance.addPostFrameCallback((_) => _jump());
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _glow = null);
      });
    }
  }

  /// من نتائج البحث: ننزل إلى الجملة ونُبرزها قليلًا
  Future<void> _jump() async {
    for (var tries = 0; tries < 6; tries++) {
      final ctx = _jumpKey.currentContext;
      if (ctx != null) {
        await Scrollable.ensureVisible(ctx, alignment: 0.3, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
        return;
      }
      if (!_scroll.hasClients) {
        await Future.delayed(const Duration(milliseconds: 60));
        continue;
      }
      // الجملة لم تُبنَ بعد: نقترب منها بالتقدير ثم نحاول ثانية
      final est = (widget.jumpTo! * 150.0).clamp(0.0, _scroll.position.maxScrollExtent);
      _scroll.jumpTo(est);
      await Future.delayed(const Duration(milliseconds: 60));
    }
  }

  /// يحمّل القرآن، ويتعرّف على الآيات في المحاضرات القديمة التي سُجّلت قبل هذه الميزة.
  Future<void> _initQuran() async {
    final has = s.segments.any((e) => e.q != null);
    if (!has && !widget.settings.quranDetect) return;
    try {
      await Quran.I.load();
    } catch (_) {
      return;
    }
    var changed = false;
    if (widget.settings.quranDetect) {
      for (var i = 0; i < s.segments.length; i++) {
        if (s.segments[i].q != null) continue;
        final hit = findVerseAt(s, i);
        if (hit != null) {
          s.segments[i].q = [hit.lo, hit.hi];
          changed = true;
        }
      }
    }
    if (changed) await Store.save(s);
    if (mounted) setState(() {});
  }

  Future<void> _initAudio() async {
    final f = await Store.audioFile(s.id);
    if (f == null) return;
    _audio = f;
    try {
      await _player.setFilePath(f.path);
      _player.positionStream.listen((p) {
        final ms = p.inMilliseconds;
        int? cur;
        for (var i = 0; i < s.segments.length; i++) {
          if (s.segments[i].t <= ms) cur = i;
        }
        if (cur != _playing && mounted && _player.playing) setState(() => _playing = cur);
      });
      if (mounted) setState(() => _audioReady = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _text(int view) {
    final b = StringBuffer('${s.title}\n\n');
    final only = view == 3;
    if (only) view = 0;
    for (final e in s.segments) {
      if (only && !e.marked) continue;
      if (view != 2) b.writeln(e.ar);
      if (view != 1) b.writeln(e.src);
      final q = e.q;
      if (q != null && Quran.I.ready) {
        b.writeln('﴿${versesText(q[0], q[1])}﴾ [${Quran.I.refAr(q[0], q[1])}]');
      }
      if (view == 0) b.writeln();
    }
    return b.toString().trim();
  }

  void _copy(int view) {
    Clipboard.setData(ClipboardData(text: _text(view)));
    toast(context, t('copied'));
  }

  Future<void> _rename() async {
    final c = TextEditingController(text: s.title);
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Glass(
              radius: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t('lectureName'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: c,
                    autofocus: true,
                    textAlign: TextAlign.right,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(ctx).colorScheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                      width: double.infinity,
                      child: SoftButton(label: t('save'), onTap: () => Navigator.pop(ctx, c.text.trim()))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
    if (v != null && v.isNotEmpty) {
      setState(() => s.title = v);
      await Store.save(s);
    }
  }

  Future<void> _delete() async {
    final ok = await confirm(context,
        title: t('deleteQ'), body: t('deleteBody'), yes: t('delete'), danger: true);
    if (ok) {
      await Store.delete(s.id);
      if (mounted) Navigator.pop(context);
    }
  }

  void _seek(int i) {
    if (!_audioReady) return;
    HapticFeedback.selectionClick();
    setState(() => _playing = i);
    _player.seek(Duration(milliseconds: s.segments[i].t));
    _player.play();
  }

  String get _safeName => s.title.replaceAll(RegExp(r'[\\/:*?"<>|]'), '-');

  Future<void> _shareFile() async {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/$_safeName.txt');
    await f.writeAsString(_text(0));
    await Share.shareXFiles([XFile(f.path, mimeType: 'text/plain')], subject: s.title);
  }

  Future<void> _sharePdf() async {
    toast(context, t('preparingPdf'));
    try {
      final f = await lecturePdf(s);
      await Share.shareXFiles([XFile(f.path, mimeType: 'application/pdf')], subject: s.title);
    } catch (_) {
      if (mounted) toast(context, t('pdfFailed'));
    }
  }

  Future<void> _editInfo() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => LectureInfoPage(session: s)));
    if (mounted) setState(() {});
  }

  Future<void> _shareAudio() async {
    final a = _audio;
    if (a == null) return;
    final ext = a.path.split('.').last;
    final dir = await getTemporaryDirectory();
    final copy = await a.copy('${dir.path}/$_safeName.$ext');
    await Share.shareXFiles([XFile(copy.path, mimeType: ext == 'wav' ? 'audio/wav' : 'audio/mp4')], subject: s.title);
  }

  Future<void> _sentenceMenu(int i) async {
    HapticFeedback.mediumImpact();
    final e = s.segments[i];
    final v = await showGlassActions(context, items: [
      GlassAction('copy', CupertinoIcons.doc_on_doc, t('copySentence')),
      GlassAction('share', CupertinoIcons.square_arrow_up, t('shareSentence')),
      GlassAction('image', CupertinoIcons.photo, t('shareImage')),
      GlassAction('mark', e.marked ? CupertinoIcons.bookmark_fill : CupertinoIcons.bookmark, e.marked ? t('unmark') : t('mark')),
      GlassAction('edit', CupertinoIcons.pencil, t('editTranslation')),
      GlassAction('del', CupertinoIcons.trash, t('deleteSentence'), danger: true),
    ]);
    final both = '${e.ar}\n${e.src}';
    switch (v) {
      case 'image':
        await shareQuoteImage(context, s, e);
      case 'copy':
        Clipboard.setData(ClipboardData(text: _view == 2 ? e.src : (_view == 1 ? e.ar : both)));
        if (mounted) toast(context, t('sentenceCopied'));
      case 'share':
        await Share.share(both);
      case 'edit':
        final edited = await _editText(t('editTranslation'), e.ar, tgtLang.rtl);
        if (edited != null && edited.isNotEmpty) {
          setState(() => e.ar = edited);
          await Store.save(s);
        }
      case 'mark':
        setState(() => e.marked = !e.marked);
        await Store.save(s);
      case 'del':
        setState(() => s.segments.removeAt(i));
        await Store.save(s);
        if (mounted) toast(context, t('sentenceDeleted'));
    }
  }

  Future<String?> _editText(String title, String initial, bool rtl) {
    final c = TextEditingController(text: initial);
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Glass(
              radius: 30,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: c,
                    autofocus: true,
                    maxLines: 6,
                    minLines: 2,
                    textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(ctx).colorScheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(width: double.infinity, child: SoftButton(label: t('save'), onTap: () => Navigator.pop(ctx, c.text.trim()))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _menu() async {
    final v = await showGlassActions(context, title: s.title, items: [
      GlassAction('share', CupertinoIcons.square_arrow_up, t('shareText')),
      GlassAction('pdf', CupertinoIcons.doc_richtext, t('sharePdf')),
      GlassAction('file', CupertinoIcons.doc_text_fill, t('shareFile')),
      if (_audio != null) GlassAction('audio', CupertinoIcons.waveform_circle_fill, t('shareAudio')),
      GlassAction('copy0', CupertinoIcons.doc_on_doc, t('copyBoth')),
      GlassAction('copy1', CupertinoIcons.doc_on_doc, t('copyTranslation', {'lang': langLabel(tgtLang)})),
      GlassAction('copy2', CupertinoIcons.doc_on_doc, t('copyOriginal', {'lang': langLabel(srcLang)})),
      GlassAction('rename', CupertinoIcons.pencil, t('rename')),
      GlassAction('info', CupertinoIcons.info_circle, t('lectureInfo')),
      GlassAction('publish', CupertinoIcons.globe, t('libPublish')),
      GlassAction('delete', CupertinoIcons.trash, t('deleteLecture'), danger: true),
    ]);
    switch (v) {
      case 'share':
        await Share.share(_text(_view), subject: s.title);
      case 'file':
        await _shareFile();
      case 'audio':
        await _shareAudio();
      case 'copy0':
        _copy(0);
      case 'copy1':
        _copy(1);
      case 'copy2':
        _copy(2);
      case 'rename':
        await _rename();
      case 'info':
        await _editInfo();
      case 'publish':
        await publishLecture(context, s);
        if (mounted) setState(() {});
      case 'pdf':
        await _sharePdf();
      case 'delete':
        await _delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fs = widget.settings.fontSize;
    final shown = [for (var i = 0; i < s.segments.length; i++) if (_view != 3 || s.segments[i].marked) i];
    return KitPage(
      title: s.title,
      actions: [
        GlassCircle(CupertinoIcons.square_arrow_up, size: 38, tip: t('share'), onTap: () => Share.share(_text(_view), subject: s.title)),
        const SizedBox(width: 8),
        GlassCircle(CupertinoIcons.ellipsis, size: 38, tip: t('more'), onTap: _menu),
      ],
      body: Stack(children: [
       Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: LensTabs(
            items: [t('together'), langLabel(tgtLang), srcName, t('bookmarked')],
            selected: _view,
            onChanged: (i) => setState(() => _view = i),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 6),
          child: Row(children: [
            Icon(CupertinoIcons.clock, size: 15, color: cs.onSurfaceVariant),
            const SizedBox(width: 4),
            Text('${fmtDate(s.created)}  •  ${fmtDuration(s.durationMs)}  •  ${t('sentences', {'n': s.segments.length})}',
                style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
          ]),
        ),
        Expanded(
          child: PinchToResize(
            value: widget.settings.fontSize,
            onChanged: (v) => setState(() => widget.settings.fontSize = v),
            onEnd: () => widget.settings.save(),
            child: shown.isEmpty
              ? Center(
                  child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(_view == 3 ? t('noBookmarks') : t('noSentences'),
                      textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, height: 1.6)),
                ))
              : ListView.builder(
                  controller: _scroll,
                  padding: EdgeInsets.fromLTRB(16, 4, 16, _audioReady ? 200 : 110),
                  itemCount: shown.length + 1,
                  itemBuilder: (_, k0) {
                    if (k0 == 0) {
                      return _view == 3 ? const SizedBox.shrink() : LectureHeader(session: s, onChanged: () => setState(() {}));
                    }
                    final k = k0 - 1;
                    final i = shown[k];
                    final e = s.segments[i];
                    final view = _view == 3 ? 0 : _view;
                    final on = _playing == i;
                    final head = _view == 3 ? null : s.sections[i];
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      if (head != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                          child: Row(children: [
                            Container(width: 4, height: 18, decoration: BoxDecoration(color: accentOf(context), borderRadius: BorderRadius.circular(2))),
                            const SizedBox(width: 8),
                            Expanded(child: Text(head, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: accentOf(context)))),
                          ]),
                        ),
                      _segCard(context, i, e, view, on, fs, cs),
                    ]);
                  },
                ),
          ),
        ),
      ]),
       Positioned(
         left: 16,
         right: 16,
         bottom: (_audioReady ? 92 : 10) + MediaQuery.paddingOf(context).bottom,
         child: QuickBar(items: [
           QuickItem(CupertinoIcons.square_arrow_up, t('qShare'), () => Share.share(_text(_view), subject: s.title)),
           QuickItem(CupertinoIcons.doc_richtext, 'PDF', _sharePdf),
           QuickItem(CupertinoIcons.doc_text_search, t('qSummary'), () {
             if (_view == 3) setState(() => _view = 0);
             if (_scroll.hasClients) _scroll.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
           }),
           QuickItem(CupertinoIcons.info_circle, t('qInfo'), _editInfo),
           QuickItem(CupertinoIcons.ellipsis, t('more'), _menu),
         ]),
       ),
      ]),
    ).withPlayer(_audioReady ? _PlayerBar(player: _player) : null);
  }

  Widget _segCard(BuildContext context, int i, Segment e, int view, bool on, double fs, ColorScheme cs) {
                    return GestureDetector(
                      key: i == widget.jumpTo ? _jumpKey : null,
                      onTap: _audioReady ? () => _seek(i) : null,
                      onLongPress: () => _sentenceMenu(i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                        decoration: BoxDecoration(
                          color: cs.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: on || _glow == i ? Border.all(color: accentOf(context).withValues(alpha: 0.6), width: 1.4) : null,
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Row(children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                  color: accentOf(context).withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10)),
                              child: Text(fmtDuration(e.t),
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: accentOf(context))),
                            ),
                            if (e.marked) ...[
                              const SizedBox(width: 8),
                              Icon(CupertinoIcons.bookmark_fill, size: 18, color: accentOf(context)),
                            ],
                            const Spacer(),
                            if (_audioReady)
                              Icon(on ? CupertinoIcons.waveform : CupertinoIcons.play_circle,
                                  size: 18, color: on ? accentOf(context) : cs.outline),
                          ]),
                          const SizedBox(height: 8),
                          if (view != 2)
                            Text(e.ar.isEmpty ? '…' : e.ar,
                                textAlign: tgtLang.rtl ? TextAlign.right : TextAlign.left,
                                textDirection: tgtLang.rtl ? TextDirection.rtl : TextDirection.ltr,
                                style: TextStyle(fontFamily: fontFor(e.ar), fontSize: fs * 0.88, height: 1.65, fontWeight: FontWeight.w600)),
                          if (view == 0) ...[
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Divider(height: 1, color: cs.outlineVariant.withValues(alpha: 0.6)),
                            ),
                          ],
                          if (view != 1)
                            Text(e.src,
                                textAlign: srcLang.rtl ? TextAlign.right : TextAlign.left,
                                textDirection: srcLang.rtl ? TextDirection.rtl : TextDirection.ltr,
                                style: TextStyle(
                                    fontFamily: fontFor(e.src),
                                    fontSize: view == 2 ? fs * 0.8 : math.max(14, fs * 0.62),
                                    height: 1.55,
                                    color: view == 2 ? cs.onSurface : cs.onSurfaceVariant)),
                          if (e.q != null) VerseBlock(q: e.q!, arabicTarget: tgtLang.code == 'ar', fontSize: fs * 0.88),
                        ]),
                      ),
                    );
  }
}

extension on KitPage {
  Widget withPlayer(Widget? bar) => bar == null
      ? this
      : Stack(children: [
          Positioned.fill(child: this),
          Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: bar)),
        ]);
}

class _PlayerBar extends StatelessWidget {
  final AudioPlayer player;
  const _PlayerBar({required this.player});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Glass(
        radius: 30,
        child: StreamBuilder<Duration>(
          stream: player.positionStream,
          builder: (_, snap) {
            final pos = snap.data ?? Duration.zero;
            final dur = player.duration ?? Duration.zero;
            final max = math.max(1, dur.inMilliseconds).toDouble();
            return Padding(
              padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
              child: Row(children: [
                StreamBuilder<bool>(
                  stream: player.playingStream,
                  builder: (_, p) => IconButton(
                    iconSize: 34,
                    icon: Icon(p.data == true ? CupertinoIcons.pause_circle_fill : CupertinoIcons.play_circle_fill,
                        color: accentOf(context)),
                    onPressed: () => p.data == true ? player.pause() : player.play(),
                  ),
                ),
                IconButton(
                  icon: const Icon(CupertinoIcons.gobackward_10),
                  onPressed: () => player.seek(Duration(milliseconds: math.max(0, pos.inMilliseconds - 10000))),
                ),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                          trackHeight: 3, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7)),
                      child: Slider(
                        value: pos.inMilliseconds.toDouble().clamp(0, max).toDouble(),
                        max: max,
                        activeColor: accentOf(context),
                        onChanged: (v) => player.seek(Duration(milliseconds: v.toInt())),
                      ),
                    ),
                  ),
                ),
                Text('${fmtDuration(pos.inMilliseconds)} / ${fmtDuration(dur.inMilliseconds)}',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700)),
              ]),
            );
          },
        ),
      ),
    );
  }
}

// ═══════════════════════════ الإعدادات ═══════════════════════════

class SettingsTab extends StatefulWidget {
  final AppSettings settings;
  final VoidCallback onChanged;
  const SettingsTab({super.key, required this.settings, required this.onChanged});
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  AppSettings get st => widget.settings;
  int _count = 0;

  @override
  void initState() {
    super.initState();
    _countSessions();
  }

  Future<void> _chooseUiLang() async {
    final codes = ['auto', ...kTables.keys];
    final v = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.72),
            child: Glass(
              radius: 30,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(t('appLanguage'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                Flexible(
                  child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 10), children: [
                    for (final c in codes)
                      ListTile(
                        leading: IconSquare(c == 'auto' ? CupertinoIcons.device_phone_portrait : CupertinoIcons.bubble_left_bubble_right_fill),
                        title: Text(c == 'auto' ? t('auto') : langOf(c).native,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: st.uiLang == c ? Icon(CupertinoIcons.check_mark_circled_solid, color: accentOf(ctx)) : null,
                        onTap: () => Navigator.pop(ctx, c),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
    if (v != null && v != st.uiLang) {
      st.uiLang = v;
      I18n.apply(st);
      await _save();
    }
  }

  Future<void> _countSessions() async {
    final l = await loadSessions(st);
    if (mounted) setState(() => _count = l.length);
  }

  Future<void> _save() async {
    await st.save();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LargeTitleList(title: t('tabSettings'), children: [
        _ProCard(onChanged: () {
          widget.onChanged();
          setState(() {});
        }),
        GroupCard(
          title: t('language'),
          footer: t('langFooter'),
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: LangPair(settings: st, onChanged: () {
                widget.onChanged();
                setState(() {});
              }),
            ),
            Builder(builder: (_) {
              final (a, b) = I18n.defaultPair();
              return GroupTile(
                icon: CupertinoIcons.arrow_counterclockwise, color: IosColors.gray,
                title: t('resetLangs', {'pair': '${langLabel(langOf(a))} ${I18n.rtl ? '←' : '→'} ${langLabel(langOf(b))}'}),
                onTap: () {
                  st.sourceLang = a;
                  st.targetLang = b;
                  _save();
                },
              );
            }),
            GroupTile(
              icon: CupertinoIcons.globe, color: IosColors.blue,
              title: t('appLanguage'),
              subtitle: st.uiLang == 'auto' ? t('auto') : langLabel(langOf(st.uiLang)),
              onTap: _chooseUiLang,
            ),
          ],
        ),
        GroupCard(
          title: t('recording'),
          footer: t('recordFooter'),
          children: [
            GroupTile(
              icon: CupertinoIcons.mic_fill, color: IosColors.red,
              title: t('recordAudio'),
              trailing: Switch(
                value: st.recordAudio,
                onChanged: (v) {
                  st.recordAudio = v;
                  _save();
                },
              ),
            ),
          ],
        ),
        GroupCard(
          title: t('engines'),
          footer: t('enginesFooter'),
          children: [
            GroupTile(
              icon: CupertinoIcons.waveform, color: IosColors.pink,
              title: t('speechRecognition'),
              subtitle: st.engine == 'deepgram' && st.lang.deepgramCode != null ? 'Deepgram' : (st.engine == 'deepgram' && st.lang.deepgramCode == null ? t('phoneEngineNoDg', {'lang': langLabel(st.lang)}) : t('phoneEngine')),
              onTap: () => _open(EnginePage(settings: st)),
            ),
            GroupTile(
              icon: CupertinoIcons.globe, color: IosColors.blue,
              title: t('translation'),
              subtitle: st.trEngine == 'gemini' ? 'Gemini' : t('deviceTranslate'),
              onTap: () => _open(TranslationPage(settings: st)),
            ),
          ],
        ),
        GroupCard(title: t('display'), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const IconSquare(CupertinoIcons.circle_lefthalf_fill, color: IosColors.indigo),
                const SizedBox(width: 14),
                Text(t('appearance'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              ]),
              const SizedBox(height: 12),
              LensTabs(
                items: [t('system'), t('light'), t('dark')],
                selected: switch (st.theme) { 'light' => 1, 'dark' => 2, _ => 0 },
                onChanged: (i) {
                  st.theme = ['system', 'light', 'dark'][i];
                  _save();
                },
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const IconSquare(CupertinoIcons.textformat_size, color: IosColors.blue),
                const SizedBox(width: 14),
                Expanded(child: Text(t('fontSize'), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5))),
                Text('${st.fontSize.round()}', style: TextStyle(fontWeight: FontWeight.w800, color: accentOf(context))),
              ]),
              Slider(
                value: st.fontSize.clamp(14, 40).toDouble(),
                min: 14,
                max: 40,
                divisions: 13,
                activeColor: accentOf(context),
                onChanged: (v) => setState(() => st.fontSize = v),
                onChangeEnd: (_) => _save(),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: isDark(context) ? Colors.white10 : const Color(0x0A000000),
                    borderRadius: BorderRadius.circular(16)),
                child: Text(t('preview'),
                    textAlign: TextAlign.right, style: TextStyle(fontSize: st.fontSize, height: 1.6, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
          GroupTile(
            icon: CupertinoIcons.captions_bubble_fill, color: IosColors.teal,
            title: t('showOriginal'),
            subtitle: t('showOriginalSub'),
            trailing: Switch(
              value: st.showSrcLive,
              onChanged: (v) {
                st.showSrcLive = v;
                _save();
              },
            ),
          ),
          GroupTile(
            icon: CupertinoIcons.book, color: IosColors.green,
            title: t('quranDetect'),
            subtitle: t('quranDetectSub'),
            trailing: Switch(
              value: st.quranDetect,
              onChanged: (v) {
                st.quranDetect = v;
                _save();
              },
            ),
          ),
          GroupTile(
            icon: CupertinoIcons.wand_rays, color: IosColors.purple,
            title: t('denoise'),
            subtitle: t(st.denoise == 'strong' ? 'denoiseStrong' : st.denoise == 'off' ? 'denoiseOff' : 'denoiseAuto'),
            onTap: () async {
              await chooseDenoise(context, st);
              _save();
            },
          ),
          GroupTile(
            icon: CupertinoIcons.bell_fill, color: IosColors.red,
            title: t('fridayReminder'),
            subtitle: st.fridayReminder
                ? '${(st.fridayMinutes ~/ 60).toString().padLeft(2, '0')}:${(st.fridayMinutes % 60).toString().padLeft(2, '0')}'
                : t('fridayReminderSub'),
            trailing: Switch(
              value: st.fridayReminder,
              onChanged: (v) async {
                if (v) {
                  final tm = await showTimePicker(
                      context: context, initialTime: TimeOfDay(hour: st.fridayMinutes ~/ 60, minute: st.fridayMinutes % 60));
                  if (tm == null) return;
                  st.fridayMinutes = tm.hour * 60 + tm.minute;
                }
                st.fridayReminder = v;
                final ok = await FridayReminder.apply(st);
                if (!ok) {
                  st.fridayReminder = false;
                  if (context.mounted) toast(context, t('notifDenied'));
                }
                _save();
              },
            ),
          ),
          GroupTile(
            icon: CupertinoIcons.lock_fill, color: IosColors.indigo,
            title: t('lockScreen'),
            subtitle: t('lockScreenSub'),
            trailing: Switch(
              value: st.lockScreen,
              onChanged: (v) {
                st.lockScreen = v;
                _save();
              },
            ),
          ),
          GroupTile(
            icon: CupertinoIcons.sun_max_fill, color: IosColors.yellow,
            title: t('keepScreen'),
            subtitle: t('keepScreenSub'),
            trailing: Switch(
              value: st.keepScreenOn,
              onChanged: (v) {
                st.keepScreenOn = v;
                _save();
              },
            ),
          ),
        ]),
        GroupCard(title: t('data'), footer: t('dataFooter'), children: [
          GroupTile(icon: CupertinoIcons.folder_fill, color: IosColors.teal, title: t('savedLectures'), subtitle: t('lectures', {'n': _count})),
          GroupTile(
            icon: CupertinoIcons.trash_fill, color: IosColors.red,
            title: t('deleteAll'),
            onTap: _count == 0
                ? null
                : () async {
                    final ok = await confirm(context,
                        title: t('deleteAllQ'),
                        body: t('deleteAllBody'),
                        yes: t('deleteAllBtn'),
                        danger: true);
                    if (!ok) return;
                    for (final s in await Store.list()) {
                      await Store.delete(s.id);
                    }
                    await _countSessions();
                    if (context.mounted) toast(context, t('allDeleted'));
                  },
          ),
        ]),
        GroupCard(title: t('about'), footer: t('aboutBody'), children: [
          GroupTile(
            icon: CupertinoIcons.paperplane_fill, color: IosColors.blue,
            title: t('contactDev'),
            subtitle: '@alhsaar4',
            onTap: () => launchUrl(Uri.parse('https://t.me/alhsaar4'), mode: LaunchMode.externalApplication),
          ),
          GroupTile(
            icon: CupertinoIcons.shield_lefthalf_fill, color: IosColors.gray,
            title: t('privacy'),
            subtitle: 'www774475437-svg.github.io/masjid-translate/privacy.html',
            onTap: () => launchUrl(Uri.parse('https://www774475437-svg.github.io/masjid-translate/privacy.html')),
          ),
        ]),
        GroupCard(title: t('tips'), children: [
          GroupTile(icon: CupertinoIcons.speaker_2_fill, color: IosColors.orange, title: t('tipNear'), subtitle: t('tipNearSub')),
          GroupTile(icon: CupertinoIcons.wifi, color: IosColors.blue, title: t('tipNet'), subtitle: t('tipNetSub')),
          GroupTile(icon: CupertinoIcons.sun_max_fill, color: IosColors.yellow, title: t('tipScreen'), subtitle: t('tipScreenSub')),
        ]),
        const SizedBox(height: 18),
        // سبع ضغطات على رقم النسخة تفتح خانة المطوّر
        GestureDetector(
          onTap: _versionTap,
          behavior: HitTestBehavior.opaque,
          child: Column(children: [
            Center(
              child: Text(t('version', {'v': kAppVersion}),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
            ),
            const SizedBox(height: 4),
            Center(child: Text('أبو عبد الرحمن الأثري', style: TextStyle(fontSize: 11.5, color: cs.outline))),
          ]),
        ),
      ]);
  }

  int _taps = 0;
  DateTime _lastTap = DateTime(2000);
  void _versionTap() {
    final now = DateTime.now();
    _taps = now.difference(_lastTap).inMilliseconds < 700 ? _taps + 1 : 1;
    _lastTap = now;
    if (_taps >= 7) {
      _taps = 0;
      openDeveloper(context);
    }
  }
}

class EnginePage extends StatefulWidget {
  final AppSettings settings;
  const EnginePage({super.key, required this.settings});
  @override
  State<EnginePage> createState() => _EnginePageState();
}

class _EnginePageState extends State<EnginePage> {
  // ملاحظة: بعض اللغات لا يدعمها Deepgram فيُستعمل معها محرّك الهاتف تلقائيًا
  AppSettings get st => widget.settings;
  late final _key = TextEditingController(text: st.deepgramKey);

  @override
  void dispose() {
    st.deepgramKey = _key.text.trim();
    st.save();
    _key.dispose();
    super.dispose();
  }

  Widget _choice(String value, IconData icon, String title, String sub) => GroupTile(
        icon: icon,
        title: title,
        subtitle: sub,
        trailing: st.engine == value ? Icon(CupertinoIcons.check_mark_circled_solid, color: accentOf(context)) : const SizedBox(width: 24),
        onTap: () async {
          if (value == 'deepgram' && _key.text.trim().isEmpty && !await askPro(context)) return;
          setState(() => st.engine = value);
        },
      );

  @override
  Widget build(BuildContext context) => KitPage(
        title: t('speechRecognition'),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          GroupCard(title: t('engineSection'), children: [
            _choice('device', CupertinoIcons.device_phone_portrait, t('phoneEngine'), t('phoneEngineSub')),
            _choice('deepgram', CupertinoIcons.waveform, 'Deepgram', t('deepgramSub')),
          ]),
          if (st.engine == 'deepgram')
            GroupCard(
              title: t('dgKey'),
              footer: t('keyOptional'),
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextField(
                    controller: _key,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(hintText: t('pasteKey'), border: InputBorder.none),
                  ),
                ),
              ],
            ),
        ]),
      );
}

class TranslationPage extends StatefulWidget {
  final AppSettings settings;
  const TranslationPage({super.key, required this.settings});
  @override
  State<TranslationPage> createState() => _TranslationPageState();
}

class _TranslationPageState extends State<TranslationPage> {
  AppSettings get st => widget.settings;
  late final _key = TextEditingController(text: st.geminiKey);

  @override
  void dispose() {
    st.geminiKey = _key.text.trim();
    st.save();
    _key.dispose();
    super.dispose();
  }

  Widget _choice(String value, IconData icon, String title, String sub) => GroupTile(
        icon: icon,
        title: title,
        subtitle: sub,
        trailing: st.trEngine == value ? Icon(CupertinoIcons.check_mark_circled_solid, color: accentOf(context)) : const SizedBox(width: 24),
        onTap: () async {
          if (value == 'gemini' && _key.text.trim().isEmpty && !await askPro(context)) return;
          setState(() => st.trEngine = value);
        },
      );

  @override
  Widget build(BuildContext context) => KitPage(
        title: t('translation'),
        body: ListView(padding: const EdgeInsets.only(bottom: 40), children: [
          GroupCard(title: t('howItWorks'), children: [
            GroupTile(
                icon: CupertinoIcons.bolt_fill, color: IosColors.orange,
                title: t('instant'),
                subtitle: t('instantSub')),
            GroupTile(
                icon: CupertinoIcons.lightbulb_fill, color: IosColors.yellow,
                title: t('precise'),
                subtitle: t('preciseOn')),
          ]),
          GroupCard(title: t('precise'), children: [
            _choice('gemini', CupertinoIcons.lightbulb_fill, 'Gemini', t('geminiSmart')),
            _choice('device', CupertinoIcons.device_phone_portrait, t('deviceTranslate'), t('phoneEngineSub')),
          ]),
          if (st.trEngine == 'gemini')
          GroupCard(
            title: t('geminiKey'),
            footer: t('keyOptional'),
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  controller: _key,
                  textDirection: TextDirection.ltr,
                  decoration: InputDecoration(hintText: t('pasteKey'), border: InputBorder.none),
                ),
              ),
            ],
          ),
        ]),
      );
}

/// اختيار المحرّك في الصفحة الرئيسية: العادي (مجاني) أو الأقوى (باشتراك، وساعة مجانًا).
class EngineChoice extends StatelessWidget {
  final AppSettings settings;
  final VoidCallback onChanged;
  const EngineChoice({super.key, required this.settings, required this.onChanged});

  Future<void> _pick(BuildContext context, bool strong) async {
    final st = settings;
    if (strong == st.wantsStrong) return;
    // ما دام في الساعة المجانية وقت، يعمل الأقوى مباشرة؛ صفحة الاشتراك بعد انتهائها فقط
    if (strong && !Pro.I.canUse) {
      if (await openPaywall(context) != 'pro') return;
    }
    st.setStrong(strong);
    await st.save();
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final strong = settings.wantsStrong;
    final pro = Pro.I;
    final muted = isDark(context) ? const Color(0xFFA7B6D1) : const Color(0xFF7A8499);
    final strongSub = pro.subscribed
        ? t('proActiveShort')
        : pro.hasFree
            ? t('freeMinLeft', {'n': pro.freeLeftMin})
            : t('pricePerMonth', {'price': pro.price});
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Text(t('engine'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: muted)),
        ),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: _EngineCard(
                selected: !strong,
                icon: CupertinoIcons.device_phone_portrait,
                title: t('engineNormal'),
                subtitle: t('engineNormalSub'),
                onTap: () => _pick(context, false),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _EngineCard(
                selected: strong,
                strong: true,
                icon: CupertinoIcons.bolt_fill,
                title: t('engineStrong'),
                subtitle: strongSub,
                onTap: () => _pick(context, true),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _EngineCard extends StatelessWidget {
  final bool selected, strong;
  final IconData icon;
  final String title, subtitle;
  final VoidCallback onTap;
  const _EngineCard(
      {required this.selected,
      required this.icon,
      required this.title,
      required this.subtitle,
      required this.onTap,
      this.strong = false});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = accentOf(context);
    final inner = Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(selected ? 20.5 : 22),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: strong ? kAuraGradient : null,
              color: strong ? null : accent.withValues(alpha: 0.12),
            ),
            child: Icon(icon, size: 21, color: strong ? Colors.white : accent),
          ),
          const Spacer(),
          AnimatedOpacity(
            opacity: selected ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Icon(CupertinoIcons.check_mark_circled_solid, color: accent, size: 22),
          ),
        ]),
        const SizedBox(height: 10),
        Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cs.onSurface)),
        const SizedBox(height: 2),
        if (strong && !Pro.I.subscribed && Pro.I.hasFree)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
            child: Text(subtitle, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: accent)),
          )
        else
          Text(subtitle, style: TextStyle(fontSize: 13, height: 1.45, color: cs.onSurfaceVariant)),
      ]),
    );
    return Pulse(
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: EdgeInsets.all(selected ? 1.5 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: selected ? (strong ? kAuraGradient : LinearGradient(colors: [accent, accent])) : null,
            boxShadow: [
              BoxShadow(
                  color: (selected && strong ? kAura[1] : Colors.black).withValues(alpha: selected && strong ? 0.22 : 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6))
            ],
          ),
          child: inner,
        ),
      ),
    );
  }
}

/// بطاقة الاشتراك في أعلى الإعدادات.
class _ProCard extends StatelessWidget {
  final VoidCallback onChanged;
  const _ProCard({required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final pro = Pro.I;
    final sub = pro.subscribed
        ? t('proActive')
        : pro.hasFree
            ? t('freeMinLeft', {'n': pro.freeLeftMin})
            : t('pricePerMonth', {'price': pro.price});
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Pulse(
        child: GestureDetector(
          onTap: () async {
            HapticFeedback.selectionClick();
            await openPaywall(context);
            onChanged();
          },
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0B1A36), Color(0xFF173A7A), Color(0xFF3B2F8F)],
              ),
              boxShadow: [BoxShadow(color: kAura[1].withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 8))],
            ),
            child: Row(children: [
              const VoiceOrb(size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text(t('proCardTitle'),
                          style: const TextStyle(color: Colors.white, fontSize: 16.5, fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    ProBadge(t('proName'), size: 11),
                  ]),
                  const SizedBox(height: 4),
                  Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 13)),
                ]),
              ),
              Icon(Directionality.of(context) == TextDirection.rtl ? CupertinoIcons.chevron_left : CupertinoIcons.chevron_right,
                  color: Colors.white70),
            ]),
          ),
        ),
      ),
    );
  }
}
