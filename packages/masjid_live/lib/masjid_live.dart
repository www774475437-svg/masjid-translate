import 'package:flutter/services.dart';

/// الجملة الحالية على شاشة القفل في الآيفون (النشاط المباشر).
class MasjidLive {
  static const _ch = MethodChannel('masjid_live');

  static Future<bool> start(String title, String text, bool rtl) async {
    try {
      return (await _ch.invokeMethod<bool>('start', {'title': title, 'text': text, 'rtl': rtl})) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> update(String text, bool rtl) async {
    try {
      await _ch.invokeMethod('update', {'text': text, 'rtl': rtl});
    } catch (_) {}
  }

  static Future<void> end() async {
    try {
      await _ch.invokeMethod('end');
    } catch (_) {}
  }
}
