import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'cloud.dart';
import 'i18n.dart';
import 'kit.dart';
import 'live_controller.dart';
import 'quran.dart';
import 'settings.dart';
import 'verse_ui.dart';

const kLiveSite = 'https://www774475437-svg.github.io/masjid-translate/live.html';

/// البث للمصلّين: هذا الجوال يترجم، ويرسل كل جملة إلى خادم التطبيق،
/// والمصلّون يفتحون الرابط (رمز QR) فتظهر عندهم الترجمة لحظة بلحظة، بلا تطبيق.
class Broadcaster extends ChangeNotifier {
  final LiveController c;
  final AppSettings st;
  Broadcaster(this.c, this.st);

  String? id;
  String? _key;
  WebSocketChannel? _ws;
  StreamSubscription? _sub;
  int viewers = 0;
  bool on = false;
  bool busy = false;
  bool connected = false;
  final _sent = <int, String>{};
  String _lastPartial = '';
  String _lastTitle = '';
  Timer? _partialT, _ping, _retryT;
  int _retry = 0;

  String get link => '$kLiveSite?r=$id';

  /// يبدأ البث. يرجع رسالة خطأ إن لم ينجح.
  Future<String?> start() async {
    if (on) return null;
    busy = true;
    notifyListeners();
    try {
      final r = await http
          .post(Uri.parse('$kCloudApi/live/new'), headers: {'x-app': 'masjid-translate'})
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) {
        return r.statusCode == 503 ? t('liveLimit') : t('liveFailed');
      }
      final j = jsonDecode(r.body) as Map;
      id = j['id'] as String;
      _key = j['key'] as String;
      on = true;
      c.addListener(_onChange);
      await _open();
      return null;
    } catch (_) {
      return t('liveFailed');
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> _open() async {
    _sub?.cancel();
    try {
      await _ws?.sink.close();
    } catch (_) {}
    final uri = Uri.parse('${kCloudApi.replaceFirst('https://', 'wss://')}/live/$id/host?key=$_key');
    final ws = WebSocketChannel.connect(uri);
    _ws = ws;
    try {
      await ws.ready.timeout(const Duration(seconds: 12));
    } catch (_) {
      _scheduleRetry();
      return;
    }
    connected = true;
    _retry = 0;
    _sent.clear();
    _lastPartial = '';
    _lastTitle = '';
    notifyListeners();
    _sub = ws.stream.listen((raw) {
      try {
        final m = jsonDecode(raw as String) as Map;
        if (m['t'] == 'count') {
          viewers = (m['n'] as num).toInt();
          notifyListeners();
        }
      } catch (_) {}
    }, onDone: () {
      connected = false;
      notifyListeners();
      if (on) _scheduleRetry();
    }, onError: (_) {});
    _ping?.cancel();
    _ping = Timer.periodic(const Duration(seconds: 25), (_) => _send({'t': 'ping'}));
    _onChange();
  }

  void _scheduleRetry() {
    if (!on) return;
    _retryT?.cancel();
    _retry++;
    _retryT = Timer(Duration(milliseconds: (800 * _retry).clamp(800, 8000)), _open);
  }

  void _send(Map<String, dynamic> m) {
    if (!connected) return;
    try {
      _ws?.sink.add(jsonEncode(m));
    } catch (_) {}
  }

  void _onChange() {
    if (!on || !connected) return;
    final s = c.session;
    if (s == null) return;
    if (s.title != _lastTitle) {
      _lastTitle = s.title;
      _send({'t': 'meta', 'title': s.title, 'src': st.sourceLang, 'tgt': st.targetLang});
    }
    final arabic = st.targetLang == 'ar';
    for (var i = 0; i < s.segments.length; i++) {
      final e = s.segments[i];
      final sig = '${e.ar}\u0001${e.src}\u0001${e.q}';
      if (_sent[i] == sig) continue;
      _sent[i] = sig;
      final m = <String, dynamic>{'t': 'seg', 'i': i, 'ar': e.ar, 'src': e.src};
      final q = e.q;
      if (q != null && Quran.I.ready) {
        m['vq'] = versesText(q[0], q[1]);
        m['vr'] = verseRef(q[0], q[1], arabic);
        if (!arabic) m['ve'] = [for (var g = q[0]; g <= q[1]; g++) Quran.I.english(g)].join(' ');
      }
      _send(m);
    }
    if (c.pendingAr != _lastPartial && _partialT == null) {
      _partialT = Timer(const Duration(milliseconds: 350), () {
        _partialT = null;
        if (c.pendingAr == _lastPartial) return;
        _lastPartial = c.pendingAr;
        _send({'t': 'partial', 'ar': _lastPartial});
      });
    }
  }

  /// ينهي البث (عند الانتهاء من المحاضرة أو بطلب المستخدم).
  Future<void> stop() async {
    if (!on) return;
    _onChange();
    _send({'t': 'end'});
    on = false;
    c.removeListener(_onChange);
    _ping?.cancel();
    _retryT?.cancel();
    _partialT?.cancel();
    await Future.delayed(const Duration(milliseconds: 300));
    await _sub?.cancel();
    try {
      await _ws?.sink.close();
    } catch (_) {}
    connected = false;
    viewers = 0;
    notifyListeners();
  }

  @override
  void dispose() {
    if (on) stop();
    super.dispose();
  }
}

/// زر البث في أعلى صفحة الترجمة، ومعه عدد المتابعين.
class BroadcastButton extends StatelessWidget {
  final Broadcaster b;
  const BroadcastButton({super.key, required this.b});
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: b,
        builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
          GlassCircle(
            CupertinoIcons.antenna_radiowaves_left_right,
            size: 40,
            tip: t('liveShare'),
            color: b.on ? IosColors.red : null,
            onTap: () => showBroadcastSheet(context, b),
          ),
          if (b.on)
            PositionedDirectional(
              top: -4,
              end: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(color: IosColors.red, borderRadius: BorderRadius.circular(10)),
                child: Text('${b.viewers}',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ),
        ]),
      );
}

Future<void> showBroadcastSheet(BuildContext context, Broadcaster b) async {
  if (!b.on) {
    final err = await b.start();
    if (err != null) {
      if (context.mounted) toast(context, err);
      return;
    }
  }
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _BroadcastSheet(b: b),
  );
}

class _BroadcastSheet extends StatelessWidget {
  final Broadcaster b;
  const _BroadcastSheet({required this.b});
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Glass(
          radius: 32,
          tint: 0.9,
          child: AnimatedBuilder(
            animation: b,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 22, 18),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(width: 38, height: 5, decoration: BoxDecoration(color: cs.outlineVariant, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 9, height: 9, decoration: BoxDecoration(color: b.connected ? IosColors.red : cs.outline, shape: BoxShape.circle)),
                  const SizedBox(width: 8),
                  Text(b.connected ? t('liveOn') : t('liveConnecting'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ]),
                const SizedBox(height: 4),
                Text(t('liveHint'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, height: 1.6, color: cs.onSurfaceVariant)),
                const SizedBox(height: 16),
                if (b.id != null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                    child: QrImageView(
                      data: b.link,
                      size: 210,
                      backgroundColor: Colors.white,
                      eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: Color(0xFF0E1A2E)),
                      dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: Color(0xFF0E1A2E)),
                    ),
                  ),
                const SizedBox(height: 12),
                if (b.id != null)
                  SelectableText(b.id!,
                      style: TextStyle(fontSize: 26, letterSpacing: 6, fontWeight: FontWeight.w800, color: accentOf(context))),
                const SizedBox(height: 4),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(CupertinoIcons.person_2_fill, size: 18, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(t('liveViewers', {'n': b.viewers}),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: cs.onSurfaceVariant)),
                ]),
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: SoftButton(
                      label: t('shareLink'),
                      icon: CupertinoIcons.square_arrow_up,
                      height: 52,
                      onTap: () => Share.share(b.link),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SoftButton(
                      label: t('copyLink'),
                      icon: CupertinoIcons.doc_on_doc,
                      height: 52,
                      soft: true,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: b.link));
                        toast(context, t('copied'));
                      },
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: () async {
                    await b.stop();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  icon: const Icon(CupertinoIcons.stop_circle, color: IosColors.red),
                  label: Text(t('liveStop'), style: const TextStyle(color: IosColors.red, fontWeight: FontWeight.w800)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
