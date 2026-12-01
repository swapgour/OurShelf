import 'dart:async';

import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import '../data/subscription_client.dart';

/// One purchasable option — a base plan under the `ourshelf_premium`
/// subscription product (monthly/yearly), both set up as **prepaid**
/// plans in Play Console so a purchase buys a fixed period rather than
/// auto-renewing (matches the "manual renewal" decision in the
/// subscription plan — no Play "subscription" KYC approval needed).
class SubscriptionPlan {
  const SubscriptionPlan({
    required this.basePlanId,
    required this.formattedPrice,
    required this.offerToken,
    required this.productDetails,
  });

  /// 'monthly' | 'yearly' — must match the base plan ids created in Play
  /// Console.
  final String basePlanId;

  /// Localized, store-formatted price (e.g. "₹99.00").
  final String formattedPrice;

  final String offerToken;
  final GooglePlayProductDetails productDetails;
}

/// Wraps `in_app_purchase`/`in_app_purchase_android` for the one product
/// this app sells. Purchase completion is asynchronous (it comes back
/// through Play's own UI, possibly after the app was briefly backgrounded),
/// so [buy] reports its result via [onResult] rather than a returned
/// Future — the actual confirmation arrives on [InAppPurchase.purchaseStream]
/// whenever Play gets around to it.
class PlayBillingService {
  PlayBillingService({InAppPurchase? iap, SubscriptionClient? client})
    : _iap = iap ?? InAppPurchase.instance,
      _client = client ?? SubscriptionClient();

  static const productId = 'ourshelf_premium';

  final InAppPurchase _iap;
  final SubscriptionClient _client;
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  String? _pendingBasePlanId;

  Future<bool> isAvailable() => _iap.isAvailable();

  /// Both base plans (monthly/yearly) under [productId], or an empty list
  /// if Play Console isn't set up yet / the product isn't found — callers
  /// should show a friendly "not available yet" state rather than crash.
  Future<List<SubscriptionPlan>> loadPlans() async {
    final response = await _iap.queryProductDetails({productId});
    final plans = <SubscriptionPlan>[];
    for (final details in response.productDetails) {
      if (details is! GooglePlayProductDetails) continue;
      final index = details.subscriptionIndex;
      final offerDetails = details.productDetails.subscriptionOfferDetails;
      if (index == null || offerDetails == null) continue;
      final offer = offerDetails[index];
      plans.add(
        SubscriptionPlan(
          basePlanId: offer.basePlanId,
          formattedPrice: details.price,
          offerToken: offer.offerIdToken,
          productDetails: details,
        ),
      );
    }
    return plans;
  }

  /// Starts the Play Billing purchase flow for [plan]. [onResult] fires
  /// once with `(true, null)` on a verified purchase, or `(false, reason)`
  /// if it failed, was cancelled, or couldn't be verified.
  void buy(
    SubscriptionPlan plan, {
    required String groupId,
    required void Function(bool success, String? error) onResult,
  }) {
    _pendingBasePlanId = plan.basePlanId;
    _subscription ??= _iap.purchaseStream.listen(
      (purchases) => _handlePurchases(purchases, groupId, onResult),
      onError: (Object e) => onResult(false, e.toString()),
    );
    final param = GooglePlayPurchaseParam(
      productDetails: plan.productDetails,
      offerToken: plan.offerToken,
    );
    _iap.buyNonConsumable(purchaseParam: param);
  }

  Future<void> _handlePurchases(
    List<PurchaseDetails> purchases,
    String groupId,
    void Function(bool, String?) onResult,
  ) async {
    for (final purchase in purchases) {
      switch (purchase.status) {
        case PurchaseStatus.pending:
          break;
        case PurchaseStatus.error:
          onResult(false, purchase.error?.message ?? 'Purchase failed.');
        case PurchaseStatus.canceled:
          onResult(false, null);
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          try {
            await _client.verifyPurchase(
              groupId: groupId,
              purchaseToken: purchase.verificationData.serverVerificationData,
              productId: purchase.productID,
              basePlanId: _pendingBasePlanId ?? 'monthly',
            );
            onResult(true, null);
          } catch (e) {
            onResult(false, e.toString());
          }
      }
      if (purchase.pendingCompletePurchase) {
        await _iap.completePurchase(purchase);
      }
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
  }
}
