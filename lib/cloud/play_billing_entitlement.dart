import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import 'almanac_entitlement.dart';
import 'space_cloud.dart';

const almanacOwnerMonthlyProductId = 'almanac.cloud.owner.monthly';

class EntitlementController extends ChangeNotifier {
  EntitlementController({
    FlutterSecureStorage? storage,
    this.fakeFromEnvironment = const bool.fromEnvironment(
      'ALMANAC_FAKE_OWNER_SUB',
    ),
    this.resolveCloud,
  }) : _storage = storage ?? const FlutterSecureStorage();

  static const _debugKey = 'almanac.debug.owner_sub';

  final FlutterSecureStorage _storage;
  final bool fakeFromEnvironment;
  SpaceCloud? Function()? resolveCloud;
  VoidCallback? onBillingPushed;
  StreamSubscription<List<PurchaseDetails>>? _purchases;
  var _debugUnlocked = false;
  var _playActive = false;
  var _storeAvailable = false;
  var _loaded = false;

  AlmanacEntitlement get current => AlmanacEntitlement(
    isOwnerSubscribed: fakeFromEnvironment || _debugUnlocked || _playActive,
    storeAvailable: fakeFromEnvironment || _storeAvailable,
  );

  bool get debugUnlocked => _debugUnlocked;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    if (kDebugMode) {
      try {
        _debugUnlocked = await _storage.read(key: _debugKey) == '1';
      } catch (_) {}
    }
    if (fakeFromEnvironment) {
      _storeAvailable = true;
      notifyListeners();
      return;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _storeAvailable = false;
      notifyListeners();
      return;
    }
    try {
      final shop = InAppPurchase.instance;
      _storeAvailable = await shop.isAvailable();
      if (_storeAvailable) {
        _purchases = shop.purchaseStream.listen(_onPurchases);
        await shop.restorePurchases();
      }
    } catch (_) {
      _storeAvailable = false;
    }
    notifyListeners();
  }

  Future<void> refreshFromCloud() async {}

  void _onPurchases(List<PurchaseDetails> purchases) {
    var active = _playActive;
    for (final purchase in purchases) {
      if (purchase.productID != almanacOwnerMonthlyProductId) continue;
      if (purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored) {
        active = true;
      }
      if (purchase.pendingCompletePurchase) {
        unawaited(InAppPurchase.instance.completePurchase(purchase));
      }
    }
    if (active != _playActive) {
      _playActive = active;
      notifyListeners();
    }
    if (active) {
      unawaited(_writeOwnerBilling(true));
    }
  }

  Future<void> setDebugUnlocked(bool value) async {
    if (!kDebugMode) return;
    _debugUnlocked = value;
    try {
      await _storage.write(key: _debugKey, value: value ? '1' : '0');
    } catch (_) {}
    notifyListeners();
    if (value) {
      await _writeOwnerBilling(true);
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      await _writeOwnerBilling(false);
    }
  }

  Future<bool> buy() async {
    if (!_storeAvailable) return false;
    try {
      final shop = InAppPurchase.instance;
      final response = await shop.queryProductDetails({
        almanacOwnerMonthlyProductId,
      });
      if (response.productDetails.isEmpty) return false;
      return shop.buyNonConsumable(
        purchaseParam: PurchaseParam(
          productDetails: response.productDetails.first,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> _writeOwnerBilling(bool subscribed) async {
    final cloud = resolveCloud?.call();
    if (cloud == null || !cloud.isConfigured) return;
    try {
      await cloud.setOwnerBilling(subscribed: subscribed);
    } catch (error, stackTrace) {
      // Правила Firestore запрещают клиенту писать ownerBilling.
      // Локальный Play-статус и rosterOpen всё равно нужно протолкнуть.
      debugPrint('owner billing push failed: $error\n$stackTrace');
    }
    onBillingPushed?.call();
  }

  @override
  void dispose() {
    unawaited(_purchases?.cancel());
    super.dispose();
  }
}
