import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/controllers/employee_dashboard_view_model.dart';
import 'package:mobile_application_driveos/features/analytics/presentation/widgets/dtc_alert_banner.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/work_order_detail_page.dart';

/// Personal operational dashboard for workshop technicians (`TECHNICIAN`).
class EmployeeDashboardPage extends StatefulWidget {
  /// Optional injected [EmployeeDashboardViewModel] for testing.
  final EmployeeDashboardViewModel? viewModel;

  /// Callback to switch to the Orders tab.
  final VoidCallback? onNavigateToOrders;

  /// Callback to switch to the Telemetry tab.
  final VoidCallback? onNavigateToTelemetry;

  /// Creates an [EmployeeDashboardPage].
  const EmployeeDashboardPage({
    super.key,
    this.viewModel,
    this.onNavigateToOrders,
    this.onNavigateToTelemetry,
  });

  @override
  State<EmployeeDashboardPage> createState() => _EmployeeDashboardPageState();
}

class _EmployeeDashboardPageState extends State<EmployeeDashboardPage> {
  late final EmployeeDashboardViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<EmployeeDashboardViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.init();
    });
  }

  static Color _statusColor(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' || 'READY' => DriveOSColors.preventiveGreen,
      'IN_PROGRESS' || 'IN_DIAGNOSIS' || 'DIAGNOSIS' =>
        DriveOSColors.primaryBlue,
      'IN_QUALITY_CONTROL' => DriveOSColors.secondaryTeal,
      _ => const Color(0xFFD97706),
    };
  }

  static String _statusLabel(String status) {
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

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final summary = vm.summary;
        final assignedOrders = summary?.assignedWorkOrders ?? const [];
        final branchLabel = vm.activeBranchName.trim();
        final headerSubtitle = branchLabel.isNotEmpty
            ? 'Operational Queue · $branchLabel'
            : 'Operational Queue';

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('my_summary'),
              subtitle: headerSubtitle,
              actions: [
                DriveOSProfileAvatarButton(
                  tooltip: loc.translate('profile_title'),
                ),
              ],
            ),
            body: DriveOSContentTransition(
              child: vm.isLoading && summary == null
                  ? const DriveOSSkeletonDetail(
                      key: ValueKey('employee_dashboard_skeleton'),
                    )
                  : DriveOSPullToRefresh(
                      key: const ValueKey('employee_dashboard_content'),
                      skeleton: const DriveOSSkeletonDetail(),
                      onRefresh: vm.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                        children: [
                          if (vm.error != null) ...[
                            AuthErrorBanner(message: vm.error!),
                            const SizedBox(height: 14),
                          ],
                          if (summary != null &&
                              summary.activeDtcAlertsCount > 0) ...[
                            DtcAlertBanner(
                              alertCount: summary.activeDtcAlertsCount,
                              onDetailsPressed: widget.onNavigateToTelemetry,
                            ),
                            const SizedBox(height: 16),
                          ],
                          _EmployeeTaskProgressCard(
                            assignedOrdersCount:
                                summary?.assignedWorkOrdersCount ?? 0,
                            pendingTasksCount: summary?.pendingTasksCount ?? 0,
                            doingTasksCount: summary?.doingTasksCount ?? 0,
                            completedTasksCount:
                                summary?.completedTasksCount ?? 0,
                            assignedLabel: loc.translate('assigned_orders'),
                            pendingLabel: loc.translate('pending_tasks'),
                            completedLabel: loc.translate('completed_tasks'),
                            onOrdersTap: widget.onNavigateToOrders,
                          ),
                          const SizedBox(height: 22),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                loc.translate('assigned_work_orders_title'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: DriveOSColors.graphiteText,
                                ),
                              ),
                              if (widget.onNavigateToOrders != null)
                                TextButton(
                                  onPressed: widget.onNavigateToOrders,
                                  child: Text(loc.translate('view_all')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (assignedOrders.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: DriveOSColors.borderSlate,
                                ),
                              ),
                              child: Column(
                                children: [
                                  const DriveOSEmptyStateIcon(
                                    icon: Icons.build_outlined,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    loc.translate('no_assigned_orders'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Pull down to refresh your queue.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...assignedOrders.map((item) {
                              final rawTitle = item['title']?.toString().trim();
                              final number = (rawTitle != null &&
                                      rawTitle.isNotEmpty)
                                  ? rawTitle
                                  : (item['number']?.toString() ?? 'Work Order');
                              final status = item['status']?.toString() ?? '';
                              final diagnosis =
                                  item['diagnosis']?.toString() ?? '';
                              final orderId = (item['workOrderId'] ??
                                      item['orderId'] ??
                                      item['id'])
                                  ?.toString();
                              final statusColor = _statusColor(status);

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: DriveOSTactileCard(
                                  onTap: (orderId != null && orderId.isNotEmpty)
                                      ? () async {
                                          await Navigator.of(context)
                                              .push<void>(
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  WorkOrderDetailPage(
                                                workOrderId: orderId,
                                              ),
                                            ),
                                          );
                                          if (mounted) vm.refresh();
                                        }
                                      : widget.onNavigateToOrders,
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: DriveOSColors.borderSlate,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFF0F172A)
                                              .withValues(alpha: 0.03),
                                          blurRadius: 10,
                                          offset: const Offset(0, 3),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      number,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        fontSize: 14.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color: DriveOSColors
                                                            .graphiteText,
                                                      ),
                                                    ),
                                                  ),
                                                  if (status.isNotEmpty) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 9,
                                                        vertical: 3,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: statusColor
                                                            .withAlpha(22),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(999),
                                                      ),
                                                      child: Text(
                                                        _statusLabel(status),
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: statusColor,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              if (diagnosis.isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  diagnosis,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    color: Color(0xFF64748B),
                                                  ),
                                                ),
                                              ],
                                              if (item['assignedTasks']
                                                      is List &&
                                                  (item['assignedTasks']
                                                          as List)
                                                      .isNotEmpty) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  '${(item['assignedTasks'] as List).length} assigned ${(item['assignedTasks'] as List).length == 1 ? 'task' : 'tasks'}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: DriveOSColors
                                                        .primaryBlue,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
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

class _EmployeeTaskProgressCard extends StatelessWidget {
  const _EmployeeTaskProgressCard({
    required this.assignedOrdersCount,
    required this.pendingTasksCount,
    required this.doingTasksCount,
    required this.completedTasksCount,
    required this.assignedLabel,
    required this.pendingLabel,
    required this.completedLabel,
    this.onOrdersTap,
  });

  final int assignedOrdersCount;
  final int pendingTasksCount;
  final int doingTasksCount;
  final int completedTasksCount;
  final String assignedLabel;
  final String pendingLabel;
  final String completedLabel;
  final VoidCallback? onOrdersTap;

  @override
  Widget build(BuildContext context) {
    final totalTasks =
        pendingTasksCount + doingTasksCount + completedTasksCount;
    final completionRatio =
        totalTasks > 0 ? completedTasksCount / totalTasks : 0.0;
    final completionPercent = (completionRatio * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 78,
                  height: 78,
                  child: CircularProgressIndicator(
                    value: completionRatio,
                    strokeWidth: 8,
                    backgroundColor: const Color(0xFFF1F5F9),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      DriveOSColors.preventiveGreen,
                    ),
                    strokeCap: StrokeCap.round,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$completionPercent%',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                    const Text(
                      'Done',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              children: [
                _MiniStatRow(
                  label: assignedLabel,
                  value: '$assignedOrdersCount',
                  color: DriveOSColors.graphiteText,
                  onTap: onOrdersTap,
                ),
                const SizedBox(height: 6),
                _MiniStatRow(
                  label: 'In Progress',
                  value: '$doingTasksCount',
                  color: DriveOSColors.primaryBlue,
                  onTap: onOrdersTap,
                ),
                const SizedBox(height: 6),
                _MiniStatRow(
                  label: pendingLabel,
                  value: '$pendingTasksCount',
                  color: const Color(0xFFD97706),
                  onTap: onOrdersTap,
                ),
                const SizedBox(height: 6),
                _MiniStatRow(
                  label: completedLabel,
                  value: '$completedTasksCount',
                  color: DriveOSColors.preventiveGreen,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatRow extends StatelessWidget {
  const _MiniStatRow({
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
