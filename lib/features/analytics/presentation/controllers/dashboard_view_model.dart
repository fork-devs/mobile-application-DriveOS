import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event.dart';
import 'package:mobile_application_driveos/core/domain/event/domain_event_bus.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/features/analytics/application/analytics_application.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';

/// Presentation ViewModel powering the workshop administrator dashboard.
class DashboardViewModel extends ChangeNotifier {
  final GetAnalytics _getAnalytics;
  final SessionStorage _sessionStorage;
  final DomainEventBus? _eventBus;
  final ManageWorkOrders? _manageWorkOrders;
  StreamSubscription<ActiveBranchChangedEvent>? _branchSubscription;

  /// Creates a [DashboardViewModel].
  DashboardViewModel({
    required this._getAnalytics,
    required this._sessionStorage,
    this._eventBus,
    this._manageWorkOrders,
  }) {
    _branchSubscription =
        _eventBus?.on<ActiveBranchChangedEvent>().listen((_) => refresh());
  }

  /// Whether analytics data is currently loading.
  bool isLoading = false;

  /// Latest error message, if any.
  String? error;

  /// Consolidated KPI summary for the active branch.
  BranchAnalyticsSummary? branchSummary;

  /// Consolidated network summary across all branches.
  NetworkAnalyticsSummary? networkSummary;

  /// Daily financial snapshots for the active branch and selected range.
  List<BranchFinancialSnapshot> snapshots = const [];

  /// Selected range in days (`7`, `14`, or `30`).
  int selectedRangeDays = 14;

  /// Recent work orders for the active branch.
  List<WorkOrder> recentWorkOrders = const [];

  /// Global tenant KPI summary, if available.
  TenantAnalyticsSummary? tenantSummary;

  /// Revenue trend points for the active workshop, if loaded.
  List<RevenueTrendPoint> revenueTrend = const [];

  /// Active branch identifier from [SessionStorage].
  String get activeBranchId => _sessionStorage.activeBranchId ?? '';

  /// Active branch display name from [SessionStorage].
  String get activeBranchName =>
      _sessionStorage.activeBranchName ?? 'DriveOS Branch';

  /// Loads initial dashboard KPIs.
  Future<void> init() => refresh();

  /// Refreshes branch summary, financial snapshots, network summary, and recent orders.
  Future<void> refresh() async {
    isLoading = true;
    error = null;
    notifyListeners();

    try {
      final branchId = _sessionStorage.activeBranchId;
      final hasBranch = branchId != null && branchId.isNotEmpty;

      final branchFuture = hasBranch
          ? _getAnalytics
              .branchSummary(branchId)
              .then<BranchAnalyticsSummary?>((v) => v)
              .catchError((_) => null)
          : Future<BranchAnalyticsSummary?>.value(null);

      final snapshotsFuture = hasBranch
          ? _fetchFinancialSnapshots(branchId)
          : Future<List<BranchFinancialSnapshot>>.value(const []);

      final networkFuture = _getAnalytics
          .networkSummary()
          .then<NetworkAnalyticsSummary?>((v) => v)
          .catchError((_) => null);

      final ordersFuture = _fetchActiveWorkOrders(
        hasBranch ? branchId : null,
      );

      final results = await Future.wait([
        branchFuture,
        snapshotsFuture,
        networkFuture,
        ordersFuture,
      ]);

      branchSummary = results[0] as BranchAnalyticsSummary?;
      snapshots = results[1] as List<BranchFinancialSnapshot>;
      networkSummary = results[2] as NetworkAnalyticsSummary?;
      recentWorkOrders = results[3] as List<WorkOrder>;
      isLoading = false;
      notifyListeners();
    } catch (err) {
      error = err.toString().replaceFirst('Exception: ', '');
      isLoading = false;
      notifyListeners();
    }
  }

  Future<List<WorkOrder>> _fetchActiveWorkOrders(String? branchId) async {
    final manage = _manageWorkOrders;
    if (manage == null) return const [];

    List<WorkOrder> orders = const [];
    try {
      orders = await manage.list(branchId: branchId);
      if (orders.isEmpty && branchId != null && branchId.isNotEmpty) {
        orders = await manage.list();
      }
    } catch (_) {
      if (branchId != null && branchId.isNotEmpty) {
        try {
          orders = await manage.list();
        } catch (_) {
          return const [];
        }
      } else {
        return const [];
      }
    }

    final active = orders.where((o) {
      final s = o.status.toUpperCase();
      return s != 'COMPLETED' &&
          s != 'CLOSED' &&
          s != 'CANCELLED' &&
          s != 'CANCELED' &&
          s != 'REJECTED';
    }).toList();

    return active.take(4).toList();
  }

  /// Updates the active day range (`7`, `14`, or `30`) and reloads daily snapshots.
  Future<void> setRangeDays(int days) async {
    if (selectedRangeDays == days) return;
    selectedRangeDays = days;
    notifyListeners();
    final branchId = _sessionStorage.activeBranchId;
    if (branchId == null || branchId.isEmpty) return;
    snapshots = await _fetchFinancialSnapshots(branchId);
    notifyListeners();
  }

  Future<List<BranchFinancialSnapshot>> _fetchFinancialSnapshots(
    String branchId,
  ) async {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: selectedRangeDays - 1));
    final fmt = DateFormat('yyyy-MM-dd');
    try {
      return await _getAnalytics.branchFinancial(
        branchId: branchId,
        startDate: fmt.format(start),
        endDate: fmt.format(now),
      );
    } catch (_) {
      return const [];
    }
  }

  @override
  void dispose() {
    _branchSubscription?.cancel();
    super.dispose();
  }
}
