import 'dart:async';
import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:masjid_live/masjid_live.dart';

import 'i18n.dart';
import 'live_controller.dart';
import 'settings.dart';

/// الجملة الحالية على شاشة القفل أثناء الترجمة:
/// في الآيفون «نشاط مباشر» على شاشة القفل والجزيرة الديناميكية، وفي الأندرويد إشعار ثابت بنص كبير.
class LockScreenText {
  final LiveController c;
  final AppSettings st;
  LockScreenText(this.c, this.st);

  static final _n = FlutterLocalNotificationsPlugin();
  static bool _inited = false;
  static const _id = 7071;

  bool _on = false;
  String _last = '';
  Timer? _t;
  DateTime _lastSent = DateTime(2000);

  bool get _rtl => st.target.rtl;

  String get _text {
    final now = c.pendingAr.trim();
    if (now.isNotEmpty) return now;
    final segs = c.session?.segments ?? const [];
    return segs.isEmpty ? '' : segs.last.ar.trim();
  }

  Future<void> start() async {
    if (_on || !st.lockScreen) return;
    _on = true;
    final title = c.session?.title ?? t('appName');
    if (Platform.isIOS) {
      _on = await MasjidLive.start(title, t('liveWaiting'), _rtl);
      if (!_on) return;
    } else if (Platform.isAndroid) {
      try {
        if (!_inited) {
          await _n.initialize(const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
          _inited = true;
        }
        await _n
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.requestNotificationsPermission();
      } catch (_) {
        _on = false;
        return;
      }
      await _android(t('liveWaiting'));
    } else {
      _on = false;
      return;
    }
    c.addListener(_onChange);
  }

  void _onChange() {
    if (!_on) return;
    final txt = _text;
    if (txt == _last) return;
    // آبل تحدّ من كثرة التحديث، فنرسل مرة كل ثانية تقريبًا
    final wait = 1000 - DateTime.now().difference(_lastSent).inMilliseconds;
    _t?.cancel();
    if (wait <= 0) {
      _send(txt);
    } else {
      _t = Timer(Duration(milliseconds: wait), () => _send(_text));
    }
  }

  Future<void> _send(String txt) async {
    if (!_on || txt == _last) return;
    _last = txt;
    _lastSent = DateTime.now();
    if (Platform.isIOS) {
      await MasjidLive.update(txt, _rtl);
    } else {
      await _android(txt);
    }
  }

  Future<void> _android(String txt) async {
    try {
      await _n.show(
        _id,
        c.session?.title ?? t('appName'),
        txt,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'live_text',
            t('lockScreen'),
            channelDescription: t('lockScreenSub'),
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: false,
            playSound: false,
            enableVibration: false,
            visibility: NotificationVisibility.public,
            category: AndroidNotificationCategory.status,
            styleInformation: BigTextStyleInformation(txt),
          ),
        ),
      );
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!_on) return;
    _on = false;
    _t?.cancel();
    c.removeListener(_onChange);
    if (Platform.isIOS) {
      await MasjidLive.end();
    } else if (Platform.isAndroid) {
      try {
        await _n.cancel(_id);
      } catch (_) {}
    }
  }
}
