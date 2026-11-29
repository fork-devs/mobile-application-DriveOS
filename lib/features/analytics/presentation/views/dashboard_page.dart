import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/controllers/dashboard_view_model.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/dtc_alert_banner.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/kpi_metric_card.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/quick_actions_row.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/revenue_trend_chart.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/branch_selection_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';

/// Workshop administrator analytics and executive overview dashboard.
class DashboardPage extends StatefulWidget {
  /// Optional injected [DashboardViewModel] for testing.
  final DashboardViewModel? viewModel;

  /// Callback to switch to the Orders tab.
  final VoidCallback? onNavigateToOrders;

  /// Callback to switch to the Appointments tab.
  final VoidCallback? onNavigateToAppointments;

  /// Callback to switch to the Inventory tab.
  final VoidCallback? onNavigateToInventory;

  /// Callback to switch to the Telemetry tab.
  final VoidCallback? onNavigateToIot;

  /// Creates a [DashboardPage].
  const DashboardPage({
    super.key,
    this.viewModel,
    this.onNavigateToOrders,
    this.onNavigateToAppointments,
    this.onNavigateToInventory,
    this.onNavigateToIot,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<DashboardViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.init();
    });
  }

  Future<void> _showBranchSwitcherSheet(DashboardViewModel vm) async {
    if (!getIt.isRegistered<BranchSelectionViewModel>()) {
      context.go('/branches');
      return;
    }
    final branchVm = getIt<BranchSelectionViewModel>()..loadBranches();
    final loc = AppLocalizations.of(context);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return ListenableBuilder(
          listenable: branchVm,
          builder: (context, _) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFCBD5E1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          loc.translate('switch_branch'),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            this.context.go('/branches');
                          },
                          icon: const Icon(Icons.map_outlined, size: 17),
                          label: Text(loc.translate('map_view')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (branchVm.isLoading && branchVm.branches.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (branchVm.branches.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          loc.translate('no_branches'),
                          style: const TextStyle(color: Color(0xFF64748B)),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 320),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: branchVm.branches.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final branch = branchVm.branches[index];
                            final currentBranchId = vm.branchSummary?.branchId ??
                                (getIt.isRegistered<SessionStorage>()
                                    ? getIt<SessionStorage>().activeBranchId
                                    : null);
                            final isCurrent = branch.id == currentBranchId;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () async {
                                final ok = await branchVm.selectBranch(branch);
                                if (sheetContext.mounted) {
                                  Navigator.of(sheetContext).pop();
                                }
                                if (ok && mounted) {
                                  await vm.init();
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isCurrent
                                      ? DriveOSColors.primaryBlue
                                          .withValues(alpha: 0.08)
                                      : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isCurrent
                                        ? DriveOSColors.primaryBlue
                                        : DriveOSColors.borderSlate,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.storefront_outlined,
                                      size: 20,
                                      color: isCurrent
                                          ? DriveOSColors.primaryBlue
                                          : const Color(0xFF64748B),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            branch.name,
                                            style: TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: isCurrent
                                                  ? DriveOSColors.primaryBlue
                                                  : DriveOSColors.graphiteText,
                                            ),
                                          ),
                                          if (branch.address.isNotEmpty)
                                            Text(
                                              branch.address,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (isCurrent)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 20,
                                        color: DriveOSColors.primaryBlue,
                                      ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final summary = vm.branchSummary;
        final totalRevenue =
            summary?.totalRevenue ?? vm.tenantSummary?.totalRevenue ?? 0.0;
        final completedOrders = summary?.completedWorkOrdersCount ??
            vm.tenantSummary?.completedWorkOrders ??
            0;
        final appointmentsCount = summary?.totalAppointmentsCount ?? 0;
        final lowStockCount = summary?.lowStockAlertsCount ?? 0;
        final dtcAlertsCount =
            summary?.dtcAlertsCount ?? vm.tenantSummary?.totalAlerts ?? 0;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0F172A), DriveOSColors.primaryBlue],
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 14, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withAlpha(22),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: Colors.white.withAlpha(45),
                              ),
                            ),
                            child: const Text(
                              'WORKSHOP ADMIN',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: loc.translate(
                                  'customer_directory_title',
                                ),
                                icon: const Icon(
                                  Icons.people_outline_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white.withAlpha(24),
                                ),
                                onPressed: () =>
                                    context.push('/customer-directory'),
                              ),
                              const SizedBox(width: 6),
                              IconButton(
                                tooltip: loc.translate('billing_title'),
                                icon: const Icon(
                                  Icons.receipt_long_outlined,
                                  color: Colors.white,
                                  size: 20,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.white.withAlpha(24),
                                ),
                                onPressed: () => context.push('/billing'),
                              ),
                              const SizedBox(width: 6),
                              DriveOSProfileAvatarButton(
                                tooltip: loc.translate('profile_title'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: () => _showBranchSwitcherSheet(vm),
                        borderRadius: BorderRadius.circular(10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                vm.activeBranchName,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: Colors.white70,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        loc.translate('dashboard_tab'),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            body: DriveOSContentTransition(
              child: vm.isLoading && summary == null
                  ? const DriveOSSkeletonDetail(
                      key: ValueKey('dashboard_skeleton'),
                    )
                  : DriveOSPullToRefresh(
                      key: const ValueKey('dashboard_content'),
                      skeleton: const DriveOSSkeletonDetail(),
                      onRefresh: vm.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                        children: [
                          if (vm.error != null)
                            AuthErrorBanner(message: vm.error!),
                          if (dtcAlertsCount > 0) ...[
                            DtcAlertBanner(
                              alertCount: dtcAlertsCount,
                              onDetailsPressed: widget.onNavigateToIot,
                            ),
                            const SizedBox(height: 16),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: KpiMetricCard(
                                  title: loc.translate('total_revenue'),
                                  value:
                                      'S/ ${totalRevenue.toStringAsFixed(0)}',
                                  numericValue: totalRevenue,
                                  valueFormatter: (v) =>
                                      'S/ ${v.toStringAsFixed(0)}',
                                  icon: Icons.payments_outlined,
                                  accentColor: DriveOSColors.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: KpiMetricCard(
                                  title: loc.translate('completed_orders'),
                                  value: '$completedOrders',
                                  numericValue: completedOrders.toDouble(),
                                  valueFormatter: (v) => v.round().toString(),
                                  icon: Icons.task_alt_rounded,
                                  accentColor: DriveOSColors.preventiveGreen,
                                  onTap: widget.onNavigateToOrders,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: KpiMetricCard(
                                  title: loc.translate('appointments_count'),
                                  value: '$appointmentsCount',
                                  numericValue: appointmentsCount.toDouble(),
                                  valueFormatter: (v) => v.round().toString(),
                                  icon: Icons.calendar_month_outlined,
                                  accentColor: DriveOSColors.secondaryTeal,
                                  onTap: widget.onNavigateToAppointments,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: KpiMetricCard(
                                  title: loc.translate('low_stock_alerts'),
                                  value: '$lowStockCount',
                                  numericValue: lowStockCount.toDouble(),
                                  valueFormatter: (v) => v.round().toString(),
                                  icon: Icons.inventory_2_outlined,
                                  accentColor: DriveOSColors.severityAmber,
                                  onTap: widget.onNavigateToInventory,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Text(
                            loc.translate('quick_actions'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          const SizedBox(height: 10),
                          QuickActionsRow(
                            onOrders: widget.onNavigateToOrders,
                            onAppointments: widget.onNavigateToAppointments,
                            onInventory: widget.onNavigateToInventory,
                            onBilling: () => context.push('/billing'),
                          ),
                          if (vm.revenueTrend.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            RevenueTrendChart(points: vm.revenueTrend),
                          ],
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }
}
