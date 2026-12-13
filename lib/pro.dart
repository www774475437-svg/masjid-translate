import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'demo.dart';

/// اشتراك «المحرّك الأقوى» (Deepgram لسماع الكلام و Gemini للترجمة).
/// المحرّك العادي (محرّك الهاتف) مجاني دائمًا، والأقوى ساعة مجانًا ثم باشتراك شهري.
class Pro extends ChangeNotifier {
  Pro._();
  static final I = Pro._();

  /// معرّف الاشتراك في App Store و Google Play.
  static const productId = 'masjid_pro_monthly';
  static const freeMinutes = 60;
  static const fallbackPrice = r'$3.99';

  bool onboarded = true; // شاهد صفحات الترحيب أول مرة
  int usedMs = 0; // ما استُعمل من الساعة المجانية
  int until = 0; // نهاية الاشتراك (بالمللي ثانية)
  ProductDetails? product;
  bool busy = false;

  /// المحاضرة الجارية بدأت والمحرّك الأقوى مسموح، فتكمل به حتى نهايتها.
  bool lectureGrace = false;

  StreamSubscription<List<PurchaseDetails>>? _sub;
  int _unsaved = 0;

  bool get subscribed => isDemo || DateTime.now().millisecondsSinceEpoch < until;
  int get freeLeftMs => math.max(0, freeMinutes * 60000 - usedMs);
  int get freeLeftMin => (freeLeftMs / 60000).ceil();
  bool get hasFree => freeLeftMs > 0;
  bool get canUse => subscribed || hasFree;
  String get price => product?.price ?? fallbackPrice;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    usedMs = p.getInt('proUsedMs') ?? 0;
    until = p.getInt('proUntil') ?? 0;
    onboarded = isDemo || (p.getBool('onboarded') ?? false);
  }

  Future<void> setOnboarded() async {
    onboarded = true;
    final p = await SharedPreferences.getInstance();
    await p.setBool('onboarded', true);
  }

  /// أيام التجربة المجانية في المتجر لمن لم يشترك من قبل.
  static const trialDays = 7;
  bool get trialEligible => until == 0;

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('proUsedMs', usedMs);
    await p.setInt('proUntil', until);
  }

  /// الاتصال بالمتجر في الخلفية: جلب السعر، ومتابعة الشراء والتجديد.
  Future<void> connect() async {
    if (isDemo) return;
    try {
      final iap = InAppPurchase.instance;
      _sub ??= iap.purchaseStream.listen(_onPurchases, onError: (_) {});
      if (!await iap.isAvailable()) return;
      await _query();
      // أندرويد يعيد الاشتراكات السارية فقط، بلا أي نافذة أمام المستخدم
      if (!subscribed && Platform.isAndroid) await iap.restorePurchases();
    } catch (_) {}
  }

  Future<void> _query() async {
    try {
      final r = await InAppPurchase.instance.queryProductDetails({productId});
      if (r.productDetails.isNotEmpty) {
        product = r.productDetails.first;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final p in list) {
      if (p.productID != productId) continue;
      if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
        final at = int.tryParse(p.transactionDate ?? '') ?? now;
        // كل تجديد شهري يصل عملية جديدة بتاريخه، فيمتد الاشتراك منه
        var end = at + const Duration(days: 32).inMilliseconds;
        if (Platform.isAndroid && p.status == PurchaseStatus.restored) {
          end = math.max(end, now + const Duration(days: 3).inMilliseconds);
        }
        if (end > until) until = end;
      }
      if (p.status != PurchaseStatus.pending) busy = false;
      if (p.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(p);
        } catch (_) {}
      }
    }
    await _save();
    notifyListeners();
  }

  /// يفتح نافذة الشراء من المتجر. يعيد false إن لم يكن الاشتراك متاحًا الآن.
  Future<bool> buy() async {
    if (subscribed) return true;
    try {
      if (product == null) await _query();
      final pd = product;
      if (pd == null) return false;
      busy = true;
      notifyListeners();
      final ok = await InAppPurchase.instance.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: pd));
      if (!ok) busy = false;
      notifyListeners();
      return ok;
    } catch (_) {
      busy = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> restore() async {
    try {
      await InAppPurchase.instance.restorePurchases();
    } catch (_) {}
  }

  /// يُحسب وقت المحرّك الأقوى من الساعة المجانية (لغير المشتركين).
  void addUsage(int ms) {
    if (subscribed) return;
    usedMs += ms;
    _unsaved += ms;
    if (_unsaved >= 15000) {
      _unsaved = 0;
      _save();
    }
    if (usedMs - ms < freeMinutes * 60000 && !hasFree) notifyListeners();
  }

  Future<void> flush() async {
    _unsaved = 0;
    await _save();
    notifyListeners();
  }
}
