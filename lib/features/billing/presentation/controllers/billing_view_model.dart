import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/billing/application/billing_application.dart';
import 'package:mobile_application_driveos/features/billing/domain/billing_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/usecases/manage_work_orders.dart';

/// Presentation ViewModel managing branch quotes, SUNAT vouchers, and
/// checkout payments.
class BillingViewModel extends ChangeNotifier {
  final ManageQuotes _manageQuotes;
  final ManageCheckouts _manageCheckouts;
  final ManageVouchers _manageVouchers;
  final SessionStorage _sessionStorage;
  final DomainEventBus? _eventBus;
  StreamSubscription<ActiveBranchChangedEvent>? _branchSubscription;

  /// Creates a [BillingViewModel].
  BillingViewModel({
    required this._manageQuotes,
    required this._manageCheckouts,
    required this._manageVouchers,
    required this._sessionStorage,
    this._eventBus,
  }) {
    _branchSubscription = _eventBus
        ?.on<ActiveBranchChangedEvent>()
        .listen((_) => loadBillingData());
  }

  /// Whether billing data is currently loading.
  bool isLoading = false;

  /// Latest validation or server error message, if any.
  String? errorMessage;

  /// Quotes loaded for the active branch.
  List<Quote> quotes = const [];

  /// Vouchers loaded from the billing service.
  List<Voucher> vouchers = const [];

  /// Resolved work order labels keyed by work order identifier.
  Map<String, String> workOrderLabels = const {};

  /// Resolves a human-readable label for [workOrderId].
  String resolveWorkOrderLabel(String workOrderId) {
    final resolved = workOrderLabels[workOrderId];
    if (resolved != null && resolved.isNotEmpty) return resolved;
    final shortId = workOrderId.length >= 6
        ? workOrderId.substring(0, 6)
        : workOrderId;
    return 'Order #$shortId';
  }

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Loads branch quotes and vouchers in parallel.
  Future<void> loadBillingData([String? branchId]) async {
    final targetBranch = branchId ?? activeBranchId;
    if (targetBranch.isEmpty) {
      quotes = const [];
      vouchers = const [];
      notifyListeners();
      return;
    }

    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final quotesFuture = _manageQuotes.listByBranch(branchId: targetBranch);
      final vouchersFuture = _manageVouchers.list().catchError((_) => <Voucher>[]);
      final results = await Future.wait([quotesFuture, vouchersFuture]);
      quotes = results[0] as List<Quote>;
      vouchers = results[1] as List<Voucher>;
      await _resolveWorkOrderLabels(targetBranch);
      isLoading = false;
      notifyListeners();
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _resolveWorkOrderLabels(String branchId) async {
    if (quotes.isEmpty || !getIt.isRegistered<ManageWorkOrders>()) return;
    try {
      final orders = await getIt<ManageWorkOrders>().list(branchId: branchId);
      final resolved = <String, String>{};
      for (final order in orders) {
        final hasTitle = order.title != null && order.title!.trim().isNotEmpty;
        resolved[order.orderId] = hasTitle
            ? '${order.number} · ${order.title!.trim()}'
            : order.number;
      }
      workOrderLabels = resolved;
    } catch (_) {
      // Keep fallback short order IDs when work orders lookup is unavailable.
    }
  }

  /// Updates discount percentage and notes for [quoteId].
  Future<bool> updateQuote({
    required String quoteId,
    required double discountPercentage,
    String? notes,
  }) =>
      _mutateQuote(
        () => _manageQuotes.update(
          quoteId: quoteId,
          discountPercentage: discountPercentage,
          notes: notes,
        ),
      );

  /// Approves [quoteId] and updates [quotes].
  Future<bool> approveQuote(String quoteId) =>
      _mutateQuote(() => _manageQuotes.approve(quoteId));

  /// Cancels [quoteId] and updates [quotes].
  Future<bool> cancelQuote(String quoteId) =>
      _mutateQuote(() => _manageQuotes.cancel(quoteId));

  /// Synchronizes [quoteId] with its work order items.
  Future<bool> syncQuote(String quoteId) =>
      _mutateQuote(() => _manageQuotes.sync(quoteId));

  Future<bool> _mutateQuote(Future<Quote> Function() action) async {
    try {
      final updated = await action();
      quotes = quotes.map((q) => q.id == updated.id ? updated : q).toList();
      notifyListeners();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  /// Executes a direct checkout for [quoteId] and refreshes billing data.
  Future<CheckoutResult?> executeDirectCheckout({
    required String quoteId,
    required String type,
    required String customerDocumentType,
    required String customerDocumentNumber,
    required String customerName,
    required String method,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final result = await _manageCheckouts.directCheckout(
        quoteId: quoteId,
        type: type,
        customerDocumentType: customerDocumentType,
        customerDocumentNumber: customerDocumentNumber,
        customerName: customerName,
        method: method,
      );
      await loadBillingData();
      return result;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Records a partial or full payment against [voucherId].
  Future<Voucher?> addVoucherPayment({
    required String voucherId,
    required double amount,
    required String method,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final updated = await _manageVouchers.addPayment(
        voucherId: voucherId,
        amount: amount,
        method: method,
      );
      vouchers = vouchers.map((v) => v.id == updated.id ? updated : v).toList();
      isLoading = false;
      notifyListeners();
      return updated;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _branchSubscription?.cancel();
    super.dispose();
  }
}
