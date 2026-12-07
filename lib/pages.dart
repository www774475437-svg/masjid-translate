import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import 'live_controller.dart';
import 'models.dart';
import 'settings.dart';
import 'transcript_view.dart';
import 'translator.dart';

// ───────────────────────── الصفحة الرئيسية ─────────────────────────

class HomePage extends StatefulWidget {
  final AppSettings settings;
  const HomePage({super.key, required this.settings});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Session> _sessions = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final l = await Store.list();
    if (mounted) setState(() => _sessions = l);
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('ترجمة المسجد'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'الإعدادات',
            onPressed: () => _open(SettingsPage(settings: widget.settings)),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _open(LivePage(settings: widget.settings)),
        icon: const Icon(Icons.mic),
        label: const Text('محاضرة جديدة'),
      ),
      body: _sessions.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.mosque_outlined, size: 72, color: cs.primary),
                    const SizedBox(height: 16),
                    const Text(
                      'اضغط «محاضرة جديدة» عند بدء الدرس،\nوستظهر لك الترجمة العربية فورًا.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 17, height: 1.7),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: _sessions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final s = _sessions[i];
                return ListTile(
                  leading: Icon(s.hasAudio ? Icons.graphic_eq : Icons.notes,
                      color: cs.primary),
                  title: Text(s.title),
                  subtitle: Text(
                      '${fmtDuration(s.durationMs)} • ${s.segments.length} جملة'),
                  onTap: () => _open(SessionPage(
                      session: s, settings: widget.settings)),
                );
              },
            ),
    );
  }
}

// ───────────────────────── صفحة المحاضرة المباشرة ─────────────────────────

class LivePage extends StatefulWidget {
  final AppSettings settings;
  const LivePage({super.key, required this.settings});

  @override
  State<LivePage> createState() => _LivePageState();
}

class _LivePageState extends State<LivePage> {
  late final LiveController _c = LiveController(widget.settings);
  final _scrollAr = ScrollController();
  final _scrollSrc = ScrollController();
  bool _preparing = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChange);
  }

  void _onChange() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final sc in [_scrollAr, _scrollSrc]) {
        if (sc.hasClients &&
            sc.position.maxScrollExtent - sc.offset < 250) {
          sc.animateTo(sc.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut);
        }
      }
    });
  }

  Future<void> _start() async {
    setState(() => _preparing = true);
    try {
      if (widget.settings.geminiKey.isEmpty &&
          !await Translator.isModelReady(widget.settings.lang)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('جارٍ تنزيل ملف الترجمة العربية (مرة واحدة فقط)…')));
        }
        await Translator.downloadModels(widget.settings.lang);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('تعذّر تنزيل ملف الترجمة، تأكد من الإنترنت.')));
      }
    }
    if (mounted) setState(() => _preparing = false);
    await _c.start();
  }

  Future<void> _stop() async {
    final s = await _c.stop();
    if (!mounted || s == null) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => SessionPage(session: s, settings: widget.settings)));
  }

  Future<bool> _confirmLeave() async {
    if (!_c.running) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('إنهاء المحاضرة؟'),
        content: const Text('سيُحفظ ما سُجّل حتى الآن.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('متابعة')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('إنهاء وحفظ')),
        ],
      ),
    );
    if (ok == true) await _stop();
    return false;
  }

  @override
  void dispose() {
    _c.removeListener(_onChange);
    if (_c.running) _c.stop();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _c.session;
    final segs = s?.segments ?? const <Segment>[];
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_c.running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(_c.running
                ? 'جارٍ الاستماع  ${fmtDuration(_c.elapsedMs)}'
                : 'محاضرة جديدة'),
            bottom: TabBar(tabs: [
              const Tab(text: 'العربية'),
              Tab(text: 'الأصل (${widget.settings.lang.nameAr})'),
            ]),
          ),
          body: Column(
            children: [
              if (_c.error != null)
                MaterialBanner(
                  content: Text(_c.error!),
                  actions: [
                    TextButton(
                        onPressed: () => setState(() => _c.error = null),
                        child: const Text('حسنًا'))
                  ],
                ),
              if (_c.running && !_c.recordsAudio)
                Container(
                  width: double.infinity,
                  color: cs.surfaceContainerHighest,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: const Text(
                    'محرّك الهاتف لا يسجّل الصوت. لتسجيل الصوت ودقة أعلى اختر محرّك Deepgram من الإعدادات.',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              Expanded(
                child: TabBarView(children: [
                  TranscriptView(
                    segments: segs,
                    partial: _c.partial,
                    arabic: true,
                    fontSize: widget.settings.fontSize,
                    controller: _scrollAr,
                  ),
                  TranscriptView(
                    segments: segs,
                    partial: _c.partial,
                    arabic: false,
                    fontSize: widget.settings.fontSize,
                    controller: _scrollSrc,
                  ),
                ]),
              ),
            ],
          ),
          floatingActionButtonLocation:
              FloatingActionButtonLocation.centerFloat,
          floatingActionButton: _preparing
              ? const FloatingActionButton(
                  onPressed: null, child: CircularProgressIndicator())
              : _c.running
                  ? FloatingActionButton.extended(
                      backgroundColor: cs.error,
                      foregroundColor: cs.onError,
                      onPressed: _stop,
                      icon: const Icon(Icons.stop),
                      label: const Text('إنهاء وحفظ'),
                    )
                  : s == null
                      ? FloatingActionButton.extended(
                          onPressed: _start,
                          icon: const Icon(Icons.mic),
                          label: const Text('ابدأ الاستماع'),
                        )
                      : null,
        ),
      ),
    );
  }
}

// ───────────────────────── صفحة محاضرة محفوظة ─────────────────────────

class SessionPage extends StatefulWidget {
  final Session session;
  final AppSettings settings;
  const SessionPage({super.key, required this.session, required this.settings});

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final _player = AudioPlayer();
  bool _audioReady = false;

  Session get s => widget.session;

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  Future<void> _initAudio() async {
    if (!s.hasAudio) return;
    try {
      await _player.setFilePath(await Store.audioPath(s.id));
      if (mounted) setState(() => _audioReady = true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _copy(bool arabic) {
    final text = s.segments.map((e) => arabic ? e.ar : e.src).join('\n');
    Clipboard.setData(ClipboardData(text: '${s.title}\n\n$text'));
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('تم النسخ')));
  }

  Future<void> _rename() async {
    final c = TextEditingController(text: s.title);
    final v = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('اسم المحاضرة'),
        content: TextField(controller: c, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, c.text.trim()),
              child: const Text('حفظ')),
        ],
      ),
    );
    if (v != null && v.isNotEmpty) {
      setState(() => s.title = v);
      await Store.save(s);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف المحاضرة؟'),
        content: const Text('سيُحذف النص والتسجيل نهائيًا.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف')),
        ],
      ),
    );
    if (ok == true) {
      await Store.delete(s.id);
      if (mounted) Navigator.pop(context);
    }
  }

  void _seek(Segment seg) {
    if (!_audioReady) return;
    _player.seek(Duration(milliseconds: seg.t));
    _player.play();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.title, overflow: TextOverflow.ellipsis),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) {
                switch (v) {
                  case 'ar':
                    _copy(true);
                  case 'src':
                    _copy(false);
                  case 'rename':
                    _rename();
                  case 'delete':
                    _delete();
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'ar', child: Text('نسخ الترجمة العربية')),
                PopupMenuItem(value: 'src', child: Text('نسخ النص الأصلي')),
                PopupMenuItem(value: 'rename', child: Text('تغيير الاسم')),
                PopupMenuItem(value: 'delete', child: Text('حذف')),
              ],
            ),
          ],
          bottom: TabBar(tabs: [
            const Tab(text: 'العربية'),
            Tab(
                text:
                    'الأصل (${sourceLangs.firstWhere((l) => l.code == s.sourceLang, orElse: () => sourceLangs.first).nameAr})'),
          ]),
        ),
        body: Column(
          children: [
            if (_audioReady) _PlayerBar(player: _player),
            Expanded(
              child: TabBarView(children: [
                TranscriptView(
                    segments: s.segments,
                    arabic: true,
                    fontSize: widget.settings.fontSize,
                    onTap: _audioReady ? _seek : null),
                TranscriptView(
                    segments: s.segments,
                    arabic: false,
                    fontSize: widget.settings.fontSize,
                    onTap: _audioReady ? _seek : null),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerBar extends StatelessWidget {
  final AudioPlayer player;
  const _PlayerBar({required this.player});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: StreamBuilder<Duration>(
        stream: player.positionStream,
        builder: (_, snap) {
          final pos = snap.data ?? Duration.zero;
          final dur = player.duration ?? Duration.zero;
          final max = dur.inMilliseconds.toDouble().clamp(1, double.infinity);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                StreamBuilder<bool>(
                  stream: player.playingStream,
                  builder: (_, p) => IconButton(
                    icon: Icon(
                        p.data == true ? Icons.pause : Icons.play_arrow),
                    onPressed: () =>
                        p.data == true ? player.pause() : player.play(),
                  ),
                ),
                Text(fmtDuration(pos.inMilliseconds),
                    style: const TextStyle(fontSize: 12)),
                Expanded(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Slider(
                      value: pos.inMilliseconds
                          .toDouble()
                          .clamp(0, max.toDouble())
                          .toDouble(),
                      max: max.toDouble(),
                      onChanged: (v) =>
                          player.seek(Duration(milliseconds: v.toInt())),
                    ),
                  ),
                ),
                Text(fmtDuration(dur.inMilliseconds),
                    style: const TextStyle(fontSize: 12)),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ───────────────────────── الإعدادات ─────────────────────────

class SettingsPage extends StatefulWidget {
  final AppSettings settings;
  const SettingsPage({super.key, required this.settings});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AppSettings get st => widget.settings;
  late final _dg = TextEditingController(text: st.deepgramKey);
  late final _gm = TextEditingController(text: st.geminiKey);

  Future<void> _save() async {
    st.deepgramKey = _dg.text.trim();
    st.geminiKey = _gm.text.trim();
    await st.save();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (_, __) => _save(),
      child: Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('لغة المحاضر',
                style: TextStyle(fontWeight: FontWeight.bold)),
            DropdownButton<String>(
              value: st.sourceLang,
              isExpanded: true,
              items: [
                for (final l in sourceLangs)
                  DropdownMenuItem(
                      value: l.code, child: Text('${l.nameAr} ← العربية')),
              ],
              onChanged: (v) {
                st.sourceLang = v ?? 'en';
                _save();
              },
            ),
            const SizedBox(height: 20),
            const Text('محرّك التعرف على الكلام',
                style: TextStyle(fontWeight: FontWeight.bold)),
            RadioListTile<String>(
              value: 'device',
              groupValue: st.engine,
              title: const Text('محرّك الهاتف (مجاني)'),
              subtitle: const Text('يعمل فورًا، لكنه لا يسجّل الصوت وقد يتقطّع أحيانًا'),
              onChanged: (v) {
                st.engine = v!;
                _save();
              },
            ),
            RadioListTile<String>(
              value: 'deepgram',
              groupValue: st.engine,
              title: const Text('Deepgram (الأدق، مع تسجيل الصوت)'),
              subtitle: const Text('يحتاج مفتاحًا من deepgram.com'),
              onChanged: (v) {
                st.engine = v!;
                _save();
              },
            ),
            TextField(
              controller: _dg,
              decoration: const InputDecoration(
                  labelText: 'مفتاح Deepgram', border: OutlineInputBorder()),
              textDirection: TextDirection.ltr,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 24),
            const Text('الترجمة', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text(
              'بدون مفتاح: ترجمة جوجل على الجهاز.\nمع مفتاح Gemini: ترجمة أدق تفهم سياق الدرس والمصطلحات الشرعية.',
              style: TextStyle(fontSize: 13, height: 1.6),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _gm,
              decoration: const InputDecoration(
                  labelText: 'مفتاح Gemini (اختياري)',
                  border: OutlineInputBorder()),
              textDirection: TextDirection.ltr,
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 24),
            Text('حجم الخط: ${st.fontSize.round()}',
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Slider(
              value: st.fontSize,
              min: 16,
              max: 36,
              divisions: 10,
              onChanged: (v) => setState(() => st.fontSize = v),
              onChangeEnd: (_) => _save(),
            ),
            const SizedBox(height: 32),
            const Center(
              child: Text('تطوير: أبو عبد الرحمن الأثري',
                  style: TextStyle(fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}
