import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/controllers/dashboard_view_model.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/dtc_alert_banner.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/kpi_metric_card.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/revenue_trend_chart.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';

/// Workshop administrator analytics and operational overview dashboard.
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
            header: DriveOSPageHeader(
              title: loc.translate('dashboard_tab'),
              subtitle: vm.activeBranchName,
              actions: [
                IconButton(
                  tooltip: loc.translate('switch_branch'),
                  icon: const Icon(
                    Icons.storefront_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () => context.go('/branches'),
                ),
                DriveOSProfileAvatarButton(
                  tooltip: loc.translate('profile_title'),
                ),
              ],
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
                                  valueFormatter: (v) =>
                                      v.round().toString(),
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
                                  valueFormatter: (v) =>
                                      v.round().toString(),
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
                                  valueFormatter: (v) =>
                                      v.round().toString(),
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
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              ActionChip(
                                avatar: const Icon(
                                  Icons.build_outlined,
                                  size: 18,
                                ),
                                label: Text(loc.translate('orders_tab')),
                                onPressed: widget.onNavigateToOrders,
                              ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.calendar_month_outlined,
                                  size: 18,
                                ),
                                label: Text(loc.translate('appointments_tab')),
                                onPressed: widget.onNavigateToAppointments,
                              ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.inventory_2_outlined,
                                  size: 18,
                                ),
                                label: Text(loc.translate('inventory_tab')),
                                onPressed: widget.onNavigateToInventory,
                              ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.sensors_outlined,
                                  size: 18,
                                ),
                                label: Text(loc.translate('telemetry_tab')),
                                onPressed: widget.onNavigateToIot,
                              ),
                              ActionChip(
                                avatar: const Icon(
                                  Icons.receipt_long_outlined,
                                  size: 18,
                                ),
                                label: Text(loc.translate('billing_title')),
                                onPressed: () => context.push('/billing'),
                              ),
                            ],
                          ),
                          if (vm.revenueTrend.isNotEmpty) ...[
                            const SizedBox(height: 22),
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
