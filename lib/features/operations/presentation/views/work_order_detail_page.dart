import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_photo_gallery_viewer.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/operations/application/operations_application.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_order_detail_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/work_order_task_detail_page.dart';

/// Detailed view of a single work order showing tasks, status transitions, and
/// vehicle photographic evidences.
class WorkOrderDetailPage extends StatefulWidget {
  /// Identifier of the work order to load.
  final String workOrderId;

  /// Optional injected [WorkOrderDetailViewModel] for testing.
  final WorkOrderDetailViewModel? viewModel;

  /// Whether editing actions should be hidden (customer read-only mode).
  final bool readOnly;

  /// Creates a [WorkOrderDetailPage].
  const WorkOrderDetailPage({
    super.key,
    required this.workOrderId,
    this.viewModel,
    this.readOnly = false,
  });

  @override
  State<WorkOrderDetailPage> createState() => _WorkOrderDetailPageState();
}

class _WorkOrderDetailPageState extends State<WorkOrderDetailPage> {
  late final WorkOrderDetailViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<WorkOrderDetailViewModel>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.loadOrder(widget.workOrderId);
    });
  }

  Future<void> _showAddTaskDialog() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AddTaskSheetContent(viewModel: _viewModel),
    );
  }

  Future<void> _showTaskDetailSheet(
    BuildContext context,
    WorkOrderDetailViewModel vm,
    String taskId,
  ) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => WorkOrderTaskDetailPage(
          viewModel: vm,
          taskId: taskId,
          readOnly: widget.readOnly,
        ),
      ),
    );
  }

  static Color _statusColor(String status) {
    return switch (status.toUpperCase()) {
      'COMPLETED' || 'CLOSED' => DriveOSColors.preventiveGreen,
      'IN_PROGRESS' || 'DIAGNOSIS' => DriveOSColors.primaryBlue,
      'WAITING_PARTS' || 'PENDING' || 'OPEN' => DriveOSColors.severityAmber,
      _ => DriveOSColors.secondaryTeal,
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

  Future<void> _confirmCompleteOrder(
    BuildContext context,
    WorkOrderDetailViewModel vm,
    WorkOrder order,
    String formattedTotal,
  ) async {
    final loc = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(loc.translate('complete_order')),
        content: Text(
          'Complete ${order.number} for $formattedTotal?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(loc.translate('cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0F172A),
              foregroundColor: Colors.white,
            ),
            child: Text(loc.translate('complete_order')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await vm.completeWorkOrder();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final order = vm.order;
        final vehicle = vm.vehicle;
        final customer = vm.customer;
        final isCompleted =
            order?.status.toUpperCase() == 'COMPLETED' ||
            order?.status.toUpperCase() == 'CLOSED';
        final headerSubtitle = vehicle != null
            ? '${vehicle.brand} ${vehicle.model} · ${vehicle.plate}'
            : null;
        final customerName = customer?.fullName ?? vehicle?.customerName ?? '';
        final customerPhone = customer?.phone ?? vehicle?.customerPhone ?? '';
        final totalLabel = 'S/ ${moneyFmt.format(vm.grandTotal)}';

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: (order?.title != null && order!.title!.isNotEmpty)
                  ? order.title!
                  : (order?.number ?? loc.translate('work_order_detail')),
              subtitle: (order?.title != null && order!.title!.isNotEmpty)
                  ? '${order.number}${headerSubtitle != null ? ' · $headerSubtitle' : ''}'
                  : headerSubtitle,
              showBackButton: true,
            ),
            body: vm.isLoading && order == null
                ? const DriveOSSkeletonCardList()
                : DriveOSPullToRefresh(
                    onRefresh: () => vm.loadOrder(widget.workOrderId),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                      children: [
                        if (vm.errorMessage != null) ...[
                          AuthErrorBanner(message: vm.errorMessage!),
                          const SizedBox(height: 12),
                        ],
                        if (order != null) ...[
                          // Vehicle, Customer & Diagnosis Summary Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: DriveOSColors.borderSlate,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF0F172A).withAlpha(9),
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
                                    Expanded(
                                      child: Text(
                                        order.number,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: DriveOSColors.primaryBlue,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _statusColor(order.status)
                                            .withAlpha(25),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        _statusLabel(order.status),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: _statusColor(order.status),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (vehicle != null) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${vehicle.brand} ${vehicle.model}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            color: DriveOSColors.graphiteText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: DriveOSColors.warmNeutral,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: DriveOSColors.borderSlate,
                                          ),
                                        ),
                                        child: Text(
                                          vehicle.plate,
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            fontFamily: 'monospace',
                                            color: DriveOSColors.graphiteText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (order.mileageIn != null) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.speed_rounded,
                                        size: 15,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Mileage In: ${NumberFormat('#,##0').format(order.mileageIn)} km',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (customerName.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person_outline_rounded,
                                        size: 15,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          customerPhone.isNotEmpty
                                              ? '$customerName · $customerPhone'
                                              : customerName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: Color(0xFF475569),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (order.diagnosis != null &&
                                    order.diagnosis!.isNotEmpty) ...[
                                  const Divider(height: 18),
                                  const Text(
                                    'Initial Diagnosis',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    order.diagnosis!,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                ],
                                if (order.customerConcern != null &&
                                    order.customerConcern!.isNotEmpty) ...[
                                  const Divider(height: 18),
                                  const Text(
                                    'Customer Concern',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    order.customerConcern!,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                ],
                                if (order.promisedAt != null ||
                                    order.mileageOut != null) ...[
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 6,
                                    children: [
                                      if (order.promisedAt != null)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.event_available_rounded,
                                              size: 15,
                                              color: Color(0xFF64748B),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Promised: ${DateFormat('d MMM, HH:mm').format(order.promisedAt!.toLocal())}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                          ],
                                        ),
                                      if (order.mileageOut != null)
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.speed_rounded,
                                              size: 15,
                                              color: Color(0xFF64748B),
                                            ),
                                            const SizedBox(width: 5),
                                            Text(
                                              'Mileage Out: ${NumberFormat('#,##0').format(order.mileageOut)} km',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Color(0xFF475569),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ],
                                if (order.entryInspectionImages.isNotEmpty) ...[
                                  const Divider(height: 18),
                                  Text(
                                    'Reception Photos (${order.entryInspectionImages.length})',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  SizedBox(
                                    height: 78,
                                    child: ListView.separated(
                                      scrollDirection: Axis.horizontal,
                                      itemCount:
                                          order.entryInspectionImages.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(width: 8),
                                      itemBuilder: (_, index) {
                                        final url =
                                            order.entryInspectionImages[index];
                                        return GestureDetector(
                                          onTap: () =>
                                              DriveOSPhotoGalleryViewer.open(
                                            context,
                                            imageUrls:
                                                order.entryInspectionImages,
                                            initialIndex: index,
                                            title: 'Reception',
                                          ),
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            child: Image.network(
                                              url,
                                              width: 78,
                                              height: 78,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) =>
                                                  Container(
                                                width: 78,
                                                height: 78,
                                                color:
                                                    DriveOSColors.warmNeutral,
                                                child: const Icon(
                                                  Icons.broken_image_outlined,
                                                  color: Color(0xFF94A3B8),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          if (!widget.readOnly &&
                              vm.isSupervisorOrAdmin &&
                              !isCompleted) ...[
                            _OrderWorkflowBanner(viewModel: vm),
                            const SizedBox(height: 16),
                          ],

                          // Tasks Section Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${loc.translate('tasks_section').toUpperCase()} (${vm.tasks.length})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.5,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                              if (!widget.readOnly &&
                                  vm.isSupervisorOrAdmin &&
                                  !isCompleted)
                                TextButton.icon(
                                  onPressed: _showAddTaskDialog,
                                  icon: const Icon(Icons.add_rounded, size: 17),
                                  label: Text(loc.translate('add_task')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (vm.tasks.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 20),
                              child: Column(
                                children: [
                                  const DriveOSEmptyStateIcon(
                                    icon: Icons.checklist_rounded,
                                    color: DriveOSColors.primaryBlue,
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    loc.translate('no_tasks'),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            ...vm.tasks.map(
                              (task) => _TaskCard(
                                task: task,
                                viewModel: vm,
                                readOnly: widget.readOnly,
                                orderExecutable: vm.isOrderExecutable,
                                canExecute: vm.canExecuteTask(task),
                                onTap: () =>
                                    _showTaskDetailSheet(context, vm, task.id),
                                onStart: () => vm.startTask(task.id),
                                onComplete: () => vm.completeTask(task.id),
                              ),
                            ),

                          if ((!widget.readOnly &&
                                  vm.isSupervisorOrAdmin &&
                                  vm.hasPendingSupplements) ||
                              ((widget.readOnly ||
                                      vm.isCustomerRole ||
                                      vm.isSupervisorOrAdmin) &&
                                  vm.hasSentSupplements)) ...[
                            const SizedBox(height: 8),
                            _SupplementsBanner(
                              viewModel: vm,
                              canSendToCustomer:
                                  !widget.readOnly && vm.isSupervisorOrAdmin,
                            ),
                          ],

                          const SizedBox(height: 16),

                          // Financial Summary Card
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: DriveOSColors.borderSlate,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Services / Labor',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    Text(
                                      'S/ ${moneyFmt.format(vm.servicesTotal)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Spare Parts',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF64748B),
                                      ),
                                    ),
                                    Text(
                                      'S/ ${moneyFmt.format(vm.productsTotal)}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 18),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'TOTAL',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: DriveOSColors.graphiteText,
                                      ),
                                    ),
                                    Text(
                                      totalLabel,
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: DriveOSColors.primaryBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          if (!widget.readOnly &&
                              vm.isSupervisorOrAdmin &&
                              !isCompleted) ...[
                            const SizedBox(height: 18),
                            FilledButton.icon(
                              onPressed: () => _confirmCompleteOrder(
                                context,
                                vm,
                                order,
                                totalLabel,
                              ),
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                              ),
                              label: Text(
                                '${loc.translate('complete_order')} ($totalLabel)',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF0F172A),
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(50),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                textStyle: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ] else if (isCompleted) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: DriveOSColors.preventiveGreen
                                    .withAlpha(22),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: DriveOSColors.preventiveGreen
                                      .withAlpha(70),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.verified_outlined,
                                    color: DriveOSColors.preventiveGreen,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    _statusLabel(order.status),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: DriveOSColors.preventiveGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.readOnly && vm.isSupervisorOrAdmin) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () => context.go('/billing'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: DriveOSColors.primaryBlue,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.receipt_long_rounded),
                                  label: const Text(
                                    'Proceed to Billing',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                          if (vm.evidences.isNotEmpty) ...[
                            const SizedBox(height: 20),
                            Text(
                              loc.translate('evidences_section').toUpperCase(),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 10),
                            ...vm.evidences.asMap().entries.map(
                              (entry) {
                                final idx = entry.key;
                                final e = entry.value;
                                final imageUrls = vm.evidences
                                    .map((ev) => ev.imageUrl)
                                    .where((u) => u.isNotEmpty)
                                    .toList();
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: e.imageUrl.isEmpty
                                      ? null
                                      : () => DriveOSPhotoGalleryViewer.open(
                                            context,
                                            imageUrls: imageUrls,
                                            initialIndex: idx.clamp(
                                              0,
                                              imageUrls.length - 1,
                                            ),
                                            title: e.stage,
                                          ),
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: DriveOSColors.borderSlate,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.photo_library_outlined,
                                          size: 18,
                                          color: DriveOSColors.primaryBlue,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            '${e.stage}${e.caption != null ? ' · ${e.caption}' : ''}',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                              color: DriveOSColors.graphiteText,
                                            ),
                                          ),
                                        ),
                                        if (e.imageUrl.isNotEmpty)
                                          const Icon(
                                            Icons.open_in_full_rounded,
                                            size: 16,
                                            color: DriveOSColors.primaryBlue,
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
          ),
        );
      },
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.viewModel,
    required this.readOnly,
    required this.orderExecutable,
    required this.canExecute,
    required this.onTap,
    required this.onStart,
    required this.onComplete,
  });

  final WorkOrderTask task;
  final WorkOrderDetailViewModel viewModel;
  final bool readOnly;
  final bool orderExecutable;
  final bool canExecute;
  final VoidCallback onTap;
  final VoidCallback onStart;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final status = task.status.toUpperCase();
    final isCompleted = status == 'COMPLETED';
    final isDoing = status == 'DOING';
    final statusColor = isCompleted
        ? DriveOSColors.preventiveGreen
        : isDoing
            ? DriveOSColors.secondaryTeal
            : DriveOSColors.severityAmber;
    final statusLabel = isCompleted
        ? 'Completed'
        : isDoing
            ? 'In Progress'
            : 'Pending';
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    final mechanicLabel = viewModel.resolveMechanicLabel(
      task.assignedMechanicId,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCompleted
              ? DriveOSColors.preventiveGreen.withAlpha(90)
              : DriveOSColors.borderSlate,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withAlpha(8),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withAlpha(24),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isCompleted
                                ? Icons.check_circle_rounded
                                : isDoing
                                    ? Icons.autorenew_rounded
                                    : Icons.schedule_rounded,
                            size: 13,
                            color: statusColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'S/ ${moneyFmt.format(task.totalAmount)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: DriveOSColors.primaryBlue,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: Color(0xFF94A3B8),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  task.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: DriveOSColors.graphiteText,
                    decoration:
                        isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _TaskMetaChip(
                      icon: Icons.engineering_outlined,
                      label: mechanicLabel,
                    ),
                    if (task.products.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: DriveOSColors.primaryBlue.withAlpha(12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${task.products.length} ${task.products.length == 1 ? 'part' : 'parts'}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                      ),
                    if (task.evidenceImages.isNotEmpty)
                      _TaskMetaChip(
                        icon: Icons.photo_library_outlined,
                        label: '${task.evidenceImages.length}',
                        tint: DriveOSColors.secondaryTeal,
                      ),
                  ],
                ),
                if (task.products.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DriveOSColors.warmNeutral,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: DriveOSColors.borderSlate.withAlpha(140),
                      ),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < task.products.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 12,
                              color: DriveOSColors.borderSlate.withAlpha(120),
                            ),
                          _TaskProductPreviewRow(
                            product: task.products[i],
                            name: viewModel
                                    .resolveProduct(task.products[i].productId)
                                    ?.name ??
                                task.products[i].productName ??
                                'Spare part',
                            imageUrl: viewModel
                                .resolveProduct(task.products[i].productId)
                                ?.imageUrl,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                if (!readOnly && !isCompleted && !orderExecutable) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: DriveOSColors.severityAmber.withAlpha(24),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Awaiting approval (IN_PROGRESS)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ),
                ] else if (!readOnly && !isCompleted && !canExecute) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Assigned to another technician',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ),
                ] else if (!readOnly && !isCompleted && canExecute) ...[
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: status == 'PENDING'
                        ? OutlinedButton.icon(
                            onPressed: onStart,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: DriveOSColors.primaryBlue,
                              side: const BorderSide(
                                color: DriveOSColors.primaryBlue,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 16,
                            ),
                            label: Text(
                              loc.translate('start_task'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        : DriveOSLiquidButton(
                            onPressed: onComplete,
                            icon: Icons.check_rounded,
                            label: loc.translate('complete_task'),
                            height: 36,
                            borderRadius: 10,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TaskMetaChip extends StatelessWidget {
  const _TaskMetaChip({
    required this.icon,
    required this.label,
    this.tint,
  });

  final IconData icon;
  final String label;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final bgColor = tint != null
        ? tint!.withAlpha(14)
        : DriveOSColors.warmNeutral;
    final fgColor = tint ?? DriveOSColors.graphiteText;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: tint == null
            ? Border.all(color: DriveOSColors.borderSlate.withAlpha(140))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: tint ?? const Color(0xFF64748B),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskProductPreviewRow extends StatelessWidget {
  const _TaskProductPreviewRow({
    required this.product,
    required this.name,
    this.imageUrl,
  });

  final TaskProduct product;
  final String name;
  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    return Row(
      children: [
        _SparePartThumb(imageUrl: imageUrl, size: 32, borderRadius: 8),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DriveOSColors.graphiteText,
            ),
          ),
        ),
        const SizedBox(width: 6),
        if (product.approvalStatus.toUpperCase() != 'CUSTOMER_APPROVED') ...[
          _ApprovalBadge(status: product.approvalStatus),
          const SizedBox(width: 6),
        ],
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: DriveOSColors.borderSlate),
          ),
          child: Text(
            'x${product.quantity}',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'S/ ${moneyFmt.format(product.totalAmount)}',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: DriveOSColors.primaryBlue,
          ),
        ),
      ],
    );
  }
}

class _ApprovalBadge extends StatelessWidget {
  const _ApprovalBadge({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final upper = status.toUpperCase();
    final (label, color) = switch (upper) {
      'CUSTOMER_APPROVED' => ('Approved', DriveOSColors.preventiveGreen),
      'CUSTOMER_REJECTED' => ('Rejected', DriveOSColors.severityCrimson),
      'SENT_TO_CUSTOMER' => ('Sent', DriveOSColors.primaryBlue),
      _ => ('Pending', DriveOSColors.severityAmber),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _SupplementsBanner extends StatelessWidget {
  const _SupplementsBanner({
    required this.viewModel,
    required this.canSendToCustomer,
  });

  final WorkOrderDetailViewModel viewModel;
  final bool canSendToCustomer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DriveOSColors.primaryBlue.withAlpha(10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DriveOSColors.primaryBlue.withAlpha(50)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            viewModel.hasSentSupplements
                ? 'Additional Parts Pending Approval'
                : 'Proposed Spare Parts',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.primaryBlue,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canSendToCustomer && viewModel.hasPendingSupplements)
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await viewModel.sendSupplementsToCustomer();
                    if (!context.mounted) return;
                    DriveOSToast.show(
                      context,
                      ok
                          ? 'Supplement quote sent to customer.'
                          : (viewModel.errorMessage ?? 'Action failed'),
                      type: ok
                          ? DriveOSToastType.success
                          : DriveOSToastType.error,
                    );
                  },
                  icon: const Icon(Icons.send_rounded, size: 16),
                  label: const Text('Send to Customer'),
                ),
              if (viewModel.hasSentSupplements) ...[
                FilledButton.icon(
                  onPressed: () async {
                    final ok = await viewModel.approveSupplements();
                    if (!context.mounted) return;
                    DriveOSToast.show(
                      context,
                      ok
                          ? 'Supplements approved and stock reserved.'
                          : (viewModel.errorMessage ?? 'Action failed'),
                      type: ok
                          ? DriveOSToastType.success
                          : DriveOSToastType.error,
                    );
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: DriveOSColors.preventiveGreen,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Approve'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await viewModel.rejectSupplements();
                    if (!context.mounted) return;
                    DriveOSToast.show(
                      context,
                      ok
                          ? 'Supplements rejected.'
                          : (viewModel.errorMessage ?? 'Action failed'),
                      type: ok
                          ? DriveOSToastType.info
                          : DriveOSToastType.error,
                    );
                  },
                  icon: const Icon(Icons.close_rounded, size: 16),
                  label: const Text('Reject'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SparePartThumb extends StatelessWidget {
  const _SparePartThumb({
    this.imageUrl,
    this.size = 32,
    this.borderRadius = 8,
  });

  final String? imageUrl;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: DriveOSColors.primaryBlue.withAlpha(14),
      borderRadius: BorderRadius.circular(borderRadius),
    ),
    child: Icon(
      Icons.inventory_2_outlined,
      size: size * 0.5,
      color: DriveOSColors.primaryBlue,
    ),
  );
}

class _AddTaskSheetContent extends StatefulWidget {
  const _AddTaskSheetContent({required this.viewModel});

  final WorkOrderDetailViewModel viewModel;

  @override
  State<_AddTaskSheetContent> createState() => _AddTaskSheetContentState();
}

class _AddTaskSheetContentState extends State<_AddTaskSheetContent> {
  final _serviceController = TextEditingController();
  final _descController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  List<WorkshopService> _services = const [];
  String? _selectedServiceId;
  bool _isLoadingServices = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadBranchServices();
  }

  Future<void> _loadBranchServices() async {
    if (!getIt.isRegistered<ManageWorkshopServices>()) return;
    final branchId = widget.viewModel.order?.branchId ??
        (getIt.isRegistered<SessionStorage>()
            ? getIt<SessionStorage>().activeBranchId
            : null);
    if (branchId == null || branchId.isEmpty) return;

    setState(() => _isLoadingServices = true);
    try {
      final list = await getIt<ManageWorkshopServices>().listByBranch(branchId);
      if (!mounted) return;
      setState(() {
        _services = list;
        _selectedServiceId = list.isNotEmpty ? list.first.id : null;
        _isLoadingServices = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingServices = false);
      }
    }
  }

  @override
  void dispose() {
    _serviceController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final serviceId = _services.isNotEmpty
        ? (_selectedServiceId ?? '')
        : _serviceController.text.trim();
    final ok = await widget.viewModel.addTask(
      serviceId: serviceId,
      description: _descController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (ok) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          loc.translate('add_task'),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Assign a catalog service to this work order',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: DriveOSColors.primaryBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_isLoadingServices)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(minHeight: 2),
                ),
              if (_services.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _selectedServiceId,
                  isExpanded: true,
                  decoration: authInputDecoration(
                    hintText: 'Select service',
                    prefixIcon: Icons.home_repair_service_outlined,
                  ).copyWith(labelText: 'Service'),
                  items: _services
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.id,
                          child: Text(
                            '${s.name} · S/ ${s.price.toStringAsFixed(2)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() => _selectedServiceId = value);
                  },
                )
              else
                TextFormField(
                  controller: _serviceController,
                  decoration: authInputDecoration(
                    hintText: 'Service ID',
                    prefixIcon: Icons.home_repair_service_outlined,
                  ).copyWith(labelText: 'Service ID'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descController,
                maxLines: 2,
                decoration: authInputDecoration(
                  hintText: 'Work instructions or observations',
                  prefixIcon: Icons.notes_rounded,
                ).copyWith(labelText: 'Description'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 18),
              if (_isSaving)
                SizedBox(
                  height: 48,
                  child: Center(
                    child: DriveOSInlineProgress(
                      label: loc.translate('save'),
                    ),
                  ),
                )
              else
                DriveOSLiquidButton(
                  label: loc.translate('save'),
                  expand: true,
                  height: 48,
                  borderRadius: 14,
                  onPressed: _submit,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderWorkflowBanner extends StatelessWidget {
  const _OrderWorkflowBanner({required this.viewModel});

  final WorkOrderDetailViewModel viewModel;

  Future<void> _openCreateQuoteSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CreateQuoteSheetContent(viewModel: viewModel),
    );
  }

  Future<void> _runAction(
    BuildContext context,
    Future<bool> Function() action,
    String successMessage,
  ) async {
    final ok = await action();
    if (!context.mounted) return;
    DriveOSToast.show(
      context,
      ok ? successMessage : (viewModel.errorMessage ?? 'Action failed'),
      type: ok ? DriveOSToastType.success : DriveOSToastType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = viewModel.order?.status.toUpperCase() ?? '';
    final isOpenOrReceived = status == 'OPEN' || status == 'RECEIVED';
    final isDiagnosis = status == 'IN_DIAGNOSIS' || status == 'DIAGNOSIS';
    final isQuoted = status == 'QUOTED';

    if (!isOpenOrReceived && !isDiagnosis && !isQuoted) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order Workflow',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isOpenOrReceived)
                OutlinedButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => viewModel.transitionOrder('IN_DIAGNOSIS'),
                    'Order moved to IN_DIAGNOSIS.',
                  ),
                  icon: const Icon(Icons.biotech_outlined, size: 16),
                  label: const Text('Start Diagnosis'),
                ),
              if (isOpenOrReceived || isDiagnosis)
                FilledButton.icon(
                  onPressed: () => _openCreateQuoteSheet(context),
                  icon: const Icon(Icons.request_quote_outlined, size: 16),
                  label: const Text('Send Consolidated Quote'),
                ),
              if (isQuoted)
                FilledButton.icon(
                  onPressed: () => _runAction(
                    context,
                    viewModel.approveOrder,
                    'Order approved and ready for execution.',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: DriveOSColors.preventiveGreen,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 16),
                  label: const Text('Approve & Start Work'),
                )
              else
                OutlinedButton.icon(
                  onPressed: () => _runAction(
                    context,
                    () => viewModel.transitionOrder('IN_PROGRESS'),
                    'Order moved to IN_PROGRESS.',
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 16),
                  label: const Text('Start Work'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CreateQuoteSheetContent extends StatefulWidget {
  const _CreateQuoteSheetContent({required this.viewModel});

  final WorkOrderDetailViewModel viewModel;

  @override
  State<_CreateQuoteSheetContent> createState() =>
      _CreateQuoteSheetContentState();
}

class _CreateQuoteSheetContentState extends State<_CreateQuoteSheetContent> {
  final _discountController = TextEditingController(text: '0');
  final _notesController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  @override
  void dispose() {
    _discountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSaving) return;
    final discount =
        double.tryParse(_discountController.text.trim()) ?? 0.0;
    setState(() => _isSaving = true);
    final ok = await widget.viewModel.createConsolidatedQuote(
      discountPercentage: discount,
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (ok) {
      Navigator.of(context).pop();
      DriveOSToast.show(
        context,
        'Consolidated quote created and sent.',
        type: DriveOSToastType.success,
      );
    } else {
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Could not create quote',
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: DriveOSColors.primaryBlue.withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.request_quote_outlined,
                      color: DriveOSColors.primaryBlue,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Consolidated Quote',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        Text(
                          'Consolidates all tasks and proposed parts',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: const Color(0xFF64748B),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _discountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Discount (%)',
                  filled: true,
                  fillColor: DriveOSColors.warmNeutral,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: DriveOSColors.borderSlate,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: DriveOSColors.borderSlate,
                    ),
                  ),
                ),
                validator: (v) {
                  final parsed = double.tryParse((v ?? '').trim());
                  if (parsed == null || parsed < 0 || parsed > 100) {
                    return '0 - 100';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Notes (Optional)',
                  filled: true,
                  fillColor: DriveOSColors.warmNeutral,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: DriveOSColors.borderSlate,
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: DriveOSColors.borderSlate,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              DriveOSLiquidButton(
                expand: true,
                height: 48,
                borderRadius: 14,
                icon: Icons.send_rounded,
                label: _isSaving ? 'Sending...' : 'Create & Send Quote',
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
