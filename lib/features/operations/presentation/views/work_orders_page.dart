import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/auth/mobile_role_scope.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_kanban_tab_bar.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_tactile_card.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/core/presentation/widgets/driveos_profile_avatar_button.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/work_order_detail_page.dart';

/// Filterable Kanban workshop work orders list for `WORKSHOP_ADMIN` and `TECHNICIAN`.
class WorkOrdersPage extends StatefulWidget {
  /// Optional injected [WorkOrdersViewModel] for testing.
  final WorkOrdersViewModel? viewModel;

  /// Optional explicit role scope override.
  final MobileRoleScope? roleScope;

  /// Creates a [WorkOrdersPage].
  const WorkOrdersPage({
    super.key,
    this.viewModel,
    this.roleScope,
  });

  @override
  State<WorkOrdersPage> createState() => _WorkOrdersPageState();
}

class _WorkOrdersPageState extends State<WorkOrdersPage>
    with SingleTickerProviderStateMixin {
  static const List<String?> _tabStatuses = [
    null,
    'OPEN',
    'IN_PROGRESS',
    'COMPLETED',
  ];

  late final WorkOrdersViewModel _viewModel;
  late final TabController _tabController;

  bool get _canCreateWorkOrder {
    if (widget.roleScope != null) {
      return widget.roleScope == MobileRoleScope.workshopAdmin;
    }
    if (getIt.isRegistered<SessionStorage>()) {
      return RoleRouter.resolveScopeOrNull(getIt<SessionStorage>().roles) ==
          MobileRoleScope.workshopAdmin;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<WorkOrdersViewModel>();
    _tabController = TabController(length: _tabStatuses.length, vsync: this);
    _tabController.addListener(_handleTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.init();
    });
  }

  void _handleTabChanged() {
    if (_tabController.indexIsChanging) return;
    _viewModel.setFilter(_tabStatuses[_tabController.index]);
  }

  Future<void> _openCreateWorkOrder() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CreateWorkOrderPage(viewModel: _viewModel),
      ),
    );
    if (created == true && mounted) {
      await _viewModel.loadOrders();
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final currentOrders = vm.ordersForStatus(vm.statusFilter);

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: (_canCreateWorkOrder && currentOrders.isNotEmpty)
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 84),
                  child: DriveOSPrimaryPillButton(
                    key: const Key('fab_new_work_order'),
                    icon: Icons.add_rounded,
                    label: loc.translate('new_work_order'),
                    onPressed: _openCreateWorkOrder,
                  ),
                )
              : null,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('work_orders_title'),
              subtitle: vm.activeBranchName,
              actions: [
                DriveOSProfileAvatarButton(
                  tooltip: loc.translate('profile_title'),
                ),
              ],
            ),
            body: Column(
              children: [
                DriveOSKanbanTabBar(
                  controller: _tabController,
                  tabs: [
                    DriveOSKanbanTabItem(
                      label: loc.translate('all_tab'),
                      count: vm.ordersForStatus(null).length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('open_status'),
                      count: vm.ordersForStatus('OPEN').length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('in_progress_status'),
                      count: vm.ordersForStatus('IN_PROGRESS').length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('completed_status'),
                      count: vm.ordersForStatus('COMPLETED').length,
                    ),
                  ],
                ),
                if (vm.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: AuthErrorBanner(message: vm.errorMessage!),
                  ),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: _tabStatuses
                        .map((status) => _buildOrdersTab(vm, status, loc))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOrdersTab(
    WorkOrdersViewModel vm,
    String? status,
    AppLocalizations loc,
  ) {
    final orders = vm.ordersForStatus(status);

    return DriveOSPullToRefresh(
      key: ValueKey('orders_tab_${status ?? 'all'}'),
      onRefresh: vm.loadOrders,
      child: DriveOSContentTransition(
        child: vm.isLoading && orders.isEmpty
            ? const DriveOSSkeletonCardList(
                key: ValueKey('orders_skeleton'),
              )
            : orders.isEmpty
                ? LayoutBuilder(
                    key: const ValueKey('orders_empty'),
                    builder: (context, constraints) {
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: constraints.maxHeight,
                          ),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                24,
                                24,
                                24,
                                116,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const DriveOSEmptyStateIcon(),
                                  const SizedBox(height: 16),
                                  Text(
                                    loc.translate('no_work_orders'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _canCreateWorkOrder
                                        ? loc.translate(
                                            'no_work_orders_admin_subtitle',
                                          )
                                        : loc.translate(
                                            'no_work_orders_staff_subtitle',
                                          ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  if (_canCreateWorkOrder) ...[
                                    const SizedBox(height: 20),
                                    DriveOSPrimaryPillButton(
                                      key: const Key('fab_new_work_order'),
                                      label: loc.translate('new_work_order'),
                                      icon: Icons.add_rounded,
                                      onPressed: _openCreateWorkOrder,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView.separated(
                    key: const ValueKey('orders_list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 116),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final order = orders[index];
                      return _WorkOrderCard(
                        order: order,
                        vehicleTitle: vm.vehicleTitleFor(order),
                        vehiclePlate: vm.vehiclePlateFor(order),
                        customerLabel: vm.customerLabelFor(order),
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => WorkOrderDetailPage(
                                workOrderId: order.orderId,
                              ),
                            ),
                          );
                          if (mounted) {
                            vm.loadOrders();
                          }
                        },
                      );
                    },
                  ),
      ),
    );
  }
}

class _WorkOrderCard extends StatelessWidget {
  const _WorkOrderCard({
    required this.order,
    required this.vehicleTitle,
    required this.vehiclePlate,
    required this.customerLabel,
    required this.onTap,
  });

  final WorkOrder order;
  final String vehicleTitle;
  final String vehiclePlate;
  final String customerLabel;
  final VoidCallback onTap;

  static Color _statusColor(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' => DriveOSColors.preventiveGreen,
      'IN_PROGRESS' || 'DIAGNOSIS' => DriveOSColors.primaryBlue,
      'WAITING_PARTS' || 'PENDING' || 'OPEN' => DriveOSColors.severityAmber,
      _ => DriveOSColors.secondaryTeal,
    };
  }

  static double _progressForStatus(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' => 1.0,
      'IN_PROGRESS' || 'DIAGNOSIS' => 0.5,
      'QUOTED' || 'APPROVED' => 0.25,
      _ => 0.0,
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
    final statusColor = _statusColor(order.status);
    final itemsTotal = order.items.fold<double>(
      0.0,
      (sum, item) => sum + item.laborPrice,
    );
    final totalAmount = order.totalAmount ?? itemsTotal;
    final progress = _progressForStatus(order.status);
    final openedLabel = order.openedAt != null
        ? DateFormat('d MMM, HH:mm').format(order.openedAt!.toLocal())
        : null;

    return DriveOSTactileCard(
      onTap: onTap,
      child: Container(
        key: Key('work_order_card_${order.orderId}'),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: DriveOSColors.borderSlate),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.035),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: statusColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (order.title != null && order.title!.isNotEmpty)
                            ? order.title!
                            : order.number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: Color(0xFF0F172A),
                          letterSpacing: -0.2,
                        ),
                      ),
                      if (order.title != null && order.title!.isNotEmpty)
                        Text(
                          order.number,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withAlpha(22),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(order.status),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
            if (vehicleTitle.isNotEmpty || vehiclePlate.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      vehicleTitle.isNotEmpty ? vehicleTitle : 'Vehicle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: DriveOSColors.graphiteText,
                      ),
                    ),
                  ),
                  if (vehiclePlate.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: DriveOSColors.warmNeutral,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: Text(
                        vehiclePlate,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            if (customerLabel.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                customerLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF475569),
                ),
              ),
            ],
            if (order.diagnosis != null && order.diagnosis!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                order.diagnosis!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
            if (openedLabel != null) ...[
              const SizedBox(height: 6),
              Text(
                openedLabel,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 4,
                backgroundColor: const Color(0xFFF1F5F9),
                valueColor: AlwaysStoppedAnimation<Color>(
                  progress >= 1.0
                      ? DriveOSColors.preventiveGreen
                      : DriveOSColors.primaryBlue,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'S/ ${NumberFormat('#,##0.00', 'en_US').format(totalAmount)}',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: DriveOSColors.primaryBlue,
                    letterSpacing: -0.2,
                  ),
                ),
                const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: Color(0xFF94A3B8),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
