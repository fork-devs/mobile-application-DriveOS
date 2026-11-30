import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/analytics/domain/analytics_domain.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/controllers/dashboard_view_model.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/activity_bar_chart.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/dtc_alert_banner.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/quick_actions_row.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/revenue_trend_chart.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/controllers/branch_selection_view_model.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/work_order_detail_page.dart';

/// Minimalist, reactive branch analytics and operations dashboard.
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

  bool get _isOwnerAdmin {
    if (!getIt.isRegistered<SessionStorage>()) return true;
    final roles = getIt<SessionStorage>().roles;
    if (roles.isEmpty) return true;
    return RoleRouter.resolveScopeOrNull(roles) ==
        MobileRoleScope.workshopAdmin;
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
                            final currentBranchId =
                                vm.branchSummary?.branchId ??
                                    vm.activeBranchId;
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
                                                fontSize: 11.5,
                                                color: Color(0xFF64748B),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    if (isCurrent)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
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
        final isOwnerAdmin = _isOwnerAdmin;
        final summary = vm.branchSummary;
        final dtcAlertsCount = summary?.dtcAlertsCount ?? 0;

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
                            child: Text(
                              isOwnerAdmin
                                  ? loc.translate('badge_owner_admin')
                                  : loc.translate('badge_workshop_staff'),
                              style: const TextStyle(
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
                              DriveOSLiquidIconButton(
                                tooltip: loc.translate(
                                  'customer_directory_title',
                                ),
                                icon: Icons.people_outline_rounded,
                                onDarkBackground: true,
                                size: 40,
                                onPressed: () =>
                                    context.push('/customer-directory'),
                              ),
                              if (isOwnerAdmin) ...[
                                const SizedBox(width: 8),
                                DriveOSLiquidIconButton(
                                  tooltip: loc.translate('billing_title'),
                                  icon: Icons.receipt_long_outlined,
                                  onDarkBackground: true,
                                  size: 40,
                                  onPressed: () => context.push('/billing'),
                                ),
                              ],
                              const SizedBox(width: 8),
                              DriveOSProfileAvatarButton(
                                tooltip: loc.translate('profile_title'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        onTap: isOwnerAdmin
                            ? () => _showBranchSwitcherSheet(vm)
                            : null,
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
                            if (isOwnerAdmin) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 22,
                                color: Colors.white70,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isOwnerAdmin
                            ? loc.translate('executive_dashboard')
                            : loc.translate('operational_dashboard'),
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
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 108),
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
                          _ExecutiveMinimalistCard(
                            isOwnerAdmin: isOwnerAdmin,
                            summary: summary,
                            networkSummary: vm.networkSummary,
                            revenueTitle: loc.translate('month_revenue'),
                            baysTitle: loc.translate('bays_in_service'),
                            baysStatusLabel:
                                loc.translate('bays_active_label'),
                            ordersLabel: loc.translate('orders_tab'),
                            appointmentsLabel:
                                loc.translate('appointments_tab'),
                            onOpenBilling: () => context.push('/billing'),
                            onNavigateToOrders: widget.onNavigateToOrders,
                            onNavigateToAppointments:
                                widget.onNavigateToAppointments,
                            onNavigateToInventory: widget.onNavigateToInventory,
                            onNavigateToIot: widget.onNavigateToIot,
                          ),
                          const SizedBox(height: 16),
                          if (isOwnerAdmin) ...[
                            RevenueTrendChart(
                              snapshots: vm.snapshots,
                              selectedRangeDays: vm.selectedRangeDays,
                              onRangeChanged: vm.setRangeDays,
                            ),
                            const SizedBox(height: 16),
                            ActivityBarChart(snapshots: vm.snapshots),
                            const SizedBox(height: 16),
                          ],
                          QuickActionsRow(
                            onOrders: widget.onNavigateToOrders,
                            onAppointments: widget.onNavigateToAppointments,
                            onInventory: widget.onNavigateToInventory,
                            onBilling: () => context.push('/billing'),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border:
                                  Border.all(color: const Color(0xFFE8EDF4)),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0F172A)
                                      .withValues(alpha: 0.03),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      loc.translate('active_work_orders'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: widget.onNavigateToOrders,
                                      child: Text(
                                        loc.translate('view_all'),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: DriveOSColors.primaryBlue,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (vm.recentWorkOrders.isEmpty)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 16,
                                    ),
                                    child: Center(
                                      child: Text(
                                        loc.translate('no_active_orders_branch'),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  ...vm.recentWorkOrders.map(
                                    (order) => Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: _OrderPreviewRow(
                                        code: (order.title != null &&
                                                order.title!.trim().isNotEmpty)
                                            ? order.title!.trim()
                                            : (order.number.isNotEmpty
                                                ? order.number
                                                : 'WO-${order.orderId.substring(0, 6)}'),
                                        vehicle: '',
                                        service: order.diagnosis?.isNotEmpty ==
                                                true
                                            ? order.diagnosis!
                                            : loc.translate(
                                                'general_inspection',
                                              ),
                                        status: _statusLabelFor(order.status),
                                        statusColor:
                                            _statusColorFor(order.status),
                                        onTap: () async {
                                          await Navigator.of(context).push<void>(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  WorkOrderDetailPage(
                                                workOrderId: order.orderId,
                                              ),
                                            ),
                                          );
                                          if (mounted) vm.refresh();
                                        },
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  static Color _statusColorFor(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' => DriveOSColors.preventiveGreen,
      'IN_PROGRESS' || 'DIAGNOSIS' || 'IN_DIAGNOSIS' =>
        DriveOSColors.primaryBlue,
      'WAITING_PARTS' || 'PENDING' || 'OPEN' || 'RECEIVED' =>
        DriveOSColors.severityAmber,
      _ => DriveOSColors.secondaryTeal,
    };
  }

  static String _statusLabelFor(String status) {
    return switch (status.toUpperCase()) {
      'OPEN' => 'Open',
      'RECEIVED' => 'Received',
      'IN_DIAGNOSIS' || 'DIAGNOSIS' => 'In Diagnosis',
      'QUOTED' => 'Quoted',
      'APPROVED' => 'Approved',
      'IN_PROGRESS' => 'In Progress',
      'IN_QUALITY_CONTROL' => 'Quality Control',
      'READY' => 'Ready',
      'COMPLETED' => 'Completed',
      'CLOSED' => 'Closed',
      'CANCELED' || 'CANCELLED' => 'Canceled',
      'REJECTED' => 'Rejected',
      _ => status
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
          .join(' '),
    };
  }
}

class _ExecutiveMinimalistCard extends StatelessWidget {
  final bool isOwnerAdmin;
  final BranchAnalyticsSummary? summary;
  final NetworkAnalyticsSummary? networkSummary;
  final String revenueTitle;
  final String baysTitle;
  final String baysStatusLabel;
  final String ordersLabel;
  final String appointmentsLabel;
  final VoidCallback onOpenBilling;
  final VoidCallback? onNavigateToOrders;
  final VoidCallback? onNavigateToAppointments;
  final VoidCallback? onNavigateToInventory;
  final VoidCallback? onNavigateToIot;

  const _ExecutiveMinimalistCard({
    required this.isOwnerAdmin,
    required this.summary,
    required this.networkSummary,
    required this.revenueTitle,
    required this.baysTitle,
    required this.baysStatusLabel,
    required this.ordersLabel,
    required this.appointmentsLabel,
    required this.onOpenBilling,
    this.onNavigateToOrders,
    this.onNavigateToAppointments,
    this.onNavigateToInventory,
    this.onNavigateToIot,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final ordersCount = summary?.completedWorkOrdersCount ?? 0;
    final appointmentsCount = summary?.totalAppointmentsCount ?? 0;
    final totalFlow = ordersCount + appointmentsCount;
    final ordersRatio = totalFlow > 0 ? ordersCount / totalFlow : 0.5;
    final hasStockAlert = (summary?.lowStockAlertsCount ?? 0) > 0;
    final hasDtcAlert = (summary?.dtcAlertsCount ?? 0) > 0;
    final formattedRevenue =
        'S/ ${NumberFormat('#,##0.00', 'en_US').format(summary?.totalRevenue ?? 0)}';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: isOwnerAdmin ? onOpenBilling : onNavigateToOrders,
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isOwnerAdmin ? revenueTitle : baysTitle,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isOwnerAdmin ? formattedRevenue : baysStatusLabel,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.6,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOwnerAdmin && networkSummary != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: DriveOSColors.primaryBlue.withAlpha(16),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: DriveOSColors.primaryBlue.withAlpha(45),
                      ),
                    ),
                    child: Text(
                      '${loc.translate('network_prefix')}: S/ ${NumberFormat('#,##0.00', 'en_US').format(networkSummary!.totalNetworkRevenue)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.primaryBlue,
                      ),
                    ),
                  )
                else
                  const Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 16,
                    color: Color(0xFF94A3B8),
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              InkWell(
                onTap: onNavigateToOrders,
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: DriveOSColors.primaryBlue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      ordersLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onNavigateToAppointments,
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: DriveOSColors.secondaryTeal,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      appointmentsLabel,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 8,
              child: totalFlow == 0
                  ? Container(color: const Color(0xFFF1F5F9))
                  : Row(
                      children: [
                        if (ordersRatio > 0)
                          Expanded(
                            flex: (ordersRatio * 100).round().clamp(1, 99),
                            child: Container(color: DriveOSColors.primaryBlue),
                          ),
                        if (ordersRatio < 1)
                          Expanded(
                            flex: ((1 - ordersRatio) * 100)
                                .round()
                                .clamp(1, 99),
                            child:
                                Container(color: DriveOSColors.secondaryTeal),
                          ),
                      ],
                    ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: Color(0xFFF1F5F9)),
          ),
          Row(
            children: [
              Expanded(
                child: _HealthStatusPill(
                  icon: Icons.inventory_2_outlined,
                  label: hasStockAlert
                      ? loc.translate('stock_restock_needed')
                      : loc.translate('stock_healthy'),
                  color: hasStockAlert
                      ? DriveOSColors.severityAmber
                      : DriveOSColors.preventiveGreen,
                  onTap: onNavigateToInventory,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HealthStatusPill(
                  icon: Icons.sensors_rounded,
                  label: hasDtcAlert
                      ? loc.translate('obd2_review_needed')
                      : loc.translate('telemetry_stable'),
                  color: hasDtcAlert
                      ? DriveOSColors.severityCrimson
                      : DriveOSColors.secondaryTeal,
                  onTap: onNavigateToIot,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HealthStatusPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  const _HealthStatusPill({
    required this.icon,
    required this.label,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: color.withAlpha(18),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(55)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderPreviewRow extends StatelessWidget {
  final String code;
  final String vehicle;
  final String service;
  final String status;
  final Color statusColor;
  final VoidCallback? onTap;

  const _OrderPreviewRow({
    required this.code,
    required this.vehicle,
    required this.service,
    required this.status,
    required this.statusColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: statusColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                vehicle.isNotEmpty ? '$code · $vehicle' : code,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                service,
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
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            status,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: statusColor,
            ),
          ),
        ),
      ],
        ),
      ),
    );
  }
}
