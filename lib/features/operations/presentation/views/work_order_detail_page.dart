import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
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
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _TaskDetailSheet(
        viewModel: vm,
        taskId: taskId,
        readOnly: widget.readOnly,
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
              title: order?.number ?? loc.translate('work_order_detail'),
              subtitle: (order?.title != null && order!.title!.isNotEmpty)
                  ? order.title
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
                                        order.status.toUpperCase(),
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
                                if (order.title != null &&
                                    order.title!.isNotEmpty) ...[
                                  const Divider(height: 18),
                                  const Text(
                                    'Title',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    order.title!,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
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
                              if (!widget.readOnly && !isCompleted)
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

                          if (!widget.readOnly && !isCompleted) ...[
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
                                    order.status.toUpperCase(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: DriveOSColors.preventiveGreen,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.readOnly) ...[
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
    required this.canExecute,
    required this.onTap,
    required this.onStart,
    required this.onComplete,
  });

  final WorkOrderTask task;
  final WorkOrderDetailViewModel viewModel;
  final bool readOnly;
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
                if (!readOnly && !isCompleted && !canExecute) ...[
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

class _TaskDetailSheet extends StatefulWidget {
  const _TaskDetailSheet({
    required this.viewModel,
    required this.taskId,
    required this.readOnly,
  });

  final WorkOrderDetailViewModel viewModel;
  final String taskId;
  final bool readOnly;

  @override
  State<_TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<_TaskDetailSheet> {
  bool _isBusy = false;
  bool _showAddProduct = false;
  String? _selectedProductId;
  final _qtyController = TextEditingController(text: '1');
  final _manualProductController = TextEditingController();
  final _manualPriceController = TextEditingController();

  @override
  void dispose() {
    _qtyController.dispose();
    _manualProductController.dispose();
    _manualPriceController.dispose();
    super.dispose();
  }

  WorkOrderTask? get _currentTask =>
      widget.viewModel.tasks.where((t) => t.id == widget.taskId).firstOrNull;

  Future<void> _editDescription(WorkOrderTask task) async {
    final controller = TextEditingController(text: task.description);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Task'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Description',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated == null || updated.isEmpty || updated == task.description) {
      return;
    }
    setState(() => _isBusy = true);
    final ok = await widget.viewModel.updateTask(
      taskId: task.id,
      serviceId: task.serviceId,
      assignedMechanicId: task.assignedMechanicId,
      description: updated,
      evidenceImages: task.evidenceImages,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (!ok) {
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Could not update task',
        type: DriveOSToastType.error,
      );
    }
  }

  Future<void> _confirmDeleteTask(WorkOrderTask task) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Task'),
        content: Text('Delete "${task.description}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DriveOSColors.severityCrimson,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _isBusy = true);
    final ok = await widget.viewModel.deleteTask(task.id);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (ok) {
      Navigator.of(context).pop();
      DriveOSToast.show(
        context,
        'Task deleted.',
        type: DriveOSToastType.success,
      );
    } else {
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Could not delete task',
        type: DriveOSToastType.error,
      );
    }
  }

  Future<void> _pickAndUploadEvidence(
    WorkOrderTask task,
    ImageSource source,
  ) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1200,
      imageQuality: 85,
    );
    if (picked == null) return;
    setState(() => _isBusy = true);
    final ok = await widget.viewModel.uploadTaskEvidence(
      taskId: task.id,
      filePath: picked.path,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);
    DriveOSToast.show(
      context,
      ok
          ? 'Evidence uploaded.'
          : (widget.viewModel.errorMessage ?? 'Upload failed'),
      type: ok ? DriveOSToastType.success : DriveOSToastType.error,
    );
  }

  void _showEvidenceSourcePicker(WorkOrderTask task) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: DriveOSColors.primaryBlue,
                ),
                title: const Text('Take photo with camera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndUploadEvidence(task, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: DriveOSColors.primaryBlue,
                ),
                title: const Text('Choose from gallery'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickAndUploadEvidence(task, ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submitAddProduct(WorkOrderTask task) async {
    final qty = int.tryParse(_qtyController.text.trim()) ?? 1;
    if (qty < 1) return;

    String? productId = _selectedProductId;
    double unitPrice = 0;

    if (widget.viewModel.branchProducts.isNotEmpty) {
      final selected = widget.viewModel.branchProducts
          .where((p) => p.id == productId)
          .firstOrNull;
      if (selected == null) return;
      productId = selected.id;
      unitPrice = selected.salePrice;
    } else {
      productId = _manualProductController.text.trim();
      unitPrice = double.tryParse(_manualPriceController.text.trim()) ?? 0;
      if (productId.isEmpty) return;
    }

    setState(() => _isBusy = true);
    final ok = await widget.viewModel.addTaskProduct(
      taskId: task.id,
      productId: productId,
      quantity: qty,
      unitPrice: unitPrice,
    );
    if (!mounted) return;
    setState(() {
      _isBusy = false;
      if (ok) {
        _showAddProduct = false;
        _qtyController.text = '1';
      }
    });
    if (!ok) {
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Could not add spare part',
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    final dateFmt = DateFormat('d MMM, HH:mm');

    return AnimatedBuilder(
      animation: widget.viewModel,
      builder: (context, _) {
        final task = _currentTask;
        if (task == null) {
          return const SizedBox.shrink();
        }

        final catalogProducts = widget.viewModel.branchProducts;
        if (_selectedProductId == null && catalogProducts.isNotEmpty) {
          _selectedProductId = catalogProducts.first.id;
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 12,
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: DriveOSColors.borderSlate,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.status,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.primaryBlue,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              task.description,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!widget.readOnly) ...[
                        IconButton(
                          tooltip: 'Edit task',
                          onPressed: _isBusy
                              ? null
                              : () => _editDescription(task),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                        ),
                        IconButton(
                          tooltip: 'Delete task',
                          onPressed: _isBusy
                              ? null
                              : () => _confirmDeleteTask(task),
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: DriveOSColors.severityCrimson,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Grouped Metadata Card (Mechanic + Timestamps)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: DriveOSColors.warmNeutral,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: DriveOSColors.borderSlate),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _TaskMetaRow(
                          icon: Icons.engineering_outlined,
                          label: 'Mechanic',
                          value: widget.viewModel.resolveMechanicLabel(
                            task.assignedMechanicId,
                          ),
                        ),
                        if (task.createdAt != null) ...[
                          const SizedBox(height: 8),
                          _TaskMetaRow(
                            icon: Icons.schedule_rounded,
                            label: 'Created',
                            value: dateFmt.format(task.createdAt!.toLocal()),
                          ),
                        ],
                        if (task.startedAt != null) ...[
                          const SizedBox(height: 8),
                          _TaskMetaRow(
                            icon: Icons.play_circle_outline_rounded,
                            label: 'Started',
                            value: dateFmt.format(task.startedAt!.toLocal()),
                          ),
                        ],
                        if (task.completedAt != null) ...[
                          const SizedBox(height: 8),
                          _TaskMetaRow(
                            icon: Icons.check_circle_outline_rounded,
                            label: 'Completed',
                            value: dateFmt.format(task.completedAt!.toLocal()),
                          ),
                        ],
                        if (!widget.readOnly &&
                            widget.viewModel.assignableMechanics.isNotEmpty) ...[
                          const Divider(height: 18),
                          DropdownButtonFormField<String>(
                            initialValue: widget.viewModel.assignableMechanics
                                    .any(
                                      (m) =>
                                          m.employeeId ==
                                          task.assignedMechanicId,
                                    )
                                ? task.assignedMechanicId
                                : null,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              hintText: 'Assign / change mechanic',
                              prefixIcon: Icon(Icons.engineering_outlined),
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                            items: widget.viewModel.assignableMechanics
                                .map(
                                  (m) => DropdownMenuItem<String>(
                                    value: m.employeeId,
                                    child: Text(
                                      widget.viewModel.resolveMechanicLabel(
                                        m.employeeId,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _isBusy
                                ? null
                                : (mechanicId) async {
                                    if (mechanicId == null) return;
                                    setState(() => _isBusy = true);
                                    final ok = await widget.viewModel
                                        .assignMechanic(task.id, mechanicId);
                                    if (!mounted) return;
                                    setState(() => _isBusy = false);
                                    if (!ok && context.mounted) {
                                      DriveOSToast.show(
                                        context,
                                        widget.viewModel.errorMessage ??
                                            'Could not assign mechanic',
                                        type: DriveOSToastType.error,
                                      );
                                    }
                                  },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Spare parts section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Spare Parts (${task.products.length})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      if (!widget.readOnly)
                        TextButton.icon(
                          onPressed: _isBusy
                              ? null
                              : () => setState(
                                    () => _showAddProduct = !_showAddProduct,
                                  ),
                          icon: Icon(
                            _showAddProduct
                                ? Icons.close_rounded
                                : Icons.add_rounded,
                            size: 18,
                          ),
                          label: Text(_showAddProduct ? 'Cancel' : 'Add part'),
                        ),
                    ],
                  ),
                  if (_showAddProduct && !widget.readOnly) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: DriveOSColors.warmNeutral,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (catalogProducts.isNotEmpty)
                            DropdownButtonFormField<String>(
                              initialValue: _selectedProductId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Product',
                                border: OutlineInputBorder(),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                              items: catalogProducts
                                  .map(
                                    (p) => DropdownMenuItem<String>(
                                      value: p.id,
                                      child: Text(
                                        '${p.name} (S/ ${moneyFmt.format(p.salePrice)})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) =>
                                  setState(() => _selectedProductId = val),
                            )
                          else ...[
                            TextField(
                              controller: _manualProductController,
                              decoration: const InputDecoration(
                                labelText: 'Product ID',
                                border: OutlineInputBorder(),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _manualPriceController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Unit price (S/)',
                                border: OutlineInputBorder(),
                                filled: true,
                                fillColor: Colors.white,
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _qtyController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Quantity',
                                    border: OutlineInputBorder(),
                                    filled: true,
                                    fillColor: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              FilledButton(
                                onPressed: _isBusy
                                    ? null
                                    : () => _submitAddProduct(task),
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (task.products.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'No spare parts attached.',
                        style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                      ),
                    )
                  else
                    ...task.products.map((product) {
                      final resolvedName = widget.viewModel
                              .resolveProduct(product.productId)
                              ?.name ??
                          product.productId;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: DriveOSColors.warmNeutral,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: DriveOSColors.borderSlate),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    resolvedName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      _ApprovalBadge(
                                        status: product.approvalStatus,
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
                                  ),
                                ],
                              ),
                            ),
                            if (!widget.readOnly) ...[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: _isBusy || product.quantity <= 1
                                    ? null
                                    : () => widget.viewModel
                                        .updateTaskProductQuantity(
                                          taskId: task.id,
                                          productId: product.productId,
                                          quantity: product.quantity - 1,
                                        ),
                                icon: const Icon(
                                  Icons.remove_circle_outline,
                                  size: 18,
                                ),
                              ),
                              Text(
                                '${product.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: _isBusy
                                    ? null
                                    : () => widget.viewModel
                                        .updateTaskProductQuantity(
                                          taskId: task.id,
                                          productId: product.productId,
                                          quantity: product.quantity + 1,
                                        ),
                                icon: const Icon(
                                  Icons.add_circle_outline,
                                  size: 18,
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                onPressed: _isBusy
                                    ? null
                                    : () => widget.viewModel.deleteTaskProduct(
                                        taskId: task.id,
                                        productId: product.productId,
                                      ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                  color: DriveOSColors.severityCrimson,
                                ),
                              ),
                            ] else
                              Text(
                                'x${product.quantity}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  const SizedBox(height: 16),
                  // Evidence photos section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Task Evidence (${task.evidenceImages.length})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      if (!widget.readOnly)
                        TextButton.icon(
                          onPressed: _isBusy
                              ? null
                              : () => _showEvidenceSourcePicker(task),
                          icon: const Icon(
                            Icons.add_a_photo_outlined,
                            size: 18,
                          ),
                          label: const Text('Add photo'),
                        ),
                    ],
                  ),
                  if (task.evidenceImages.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        'No task evidence photos yet.',
                        style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                      ),
                    )
                  else
                    SizedBox(
                      height: 88,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: task.evidenceImages.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final url = task.evidenceImages[index];
                          return Stack(
                            children: [
                              GestureDetector(
                                onTap: () => DriveOSPhotoGalleryViewer.open(
                                  context,
                                  imageUrls: task.evidenceImages,
                                  initialIndex: index,
                                  title: 'Task Evidence',
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.network(
                                    url,
                                    width: 88,
                                    height: 88,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 88,
                                      height: 88,
                                      color: DriveOSColors.warmNeutral,
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (!widget.readOnly &&
                                  task.status.toUpperCase() != 'COMPLETED')
                                Positioned(
                                  top: 4,
                                  right: 4,
                                  child: InkWell(
                                    onTap: _isBusy
                                        ? null
                                        : () async {
                                            setState(() => _isBusy = true);
                                            final ok = await widget.viewModel
                                                .deleteTaskEvidence(
                                                  taskId: task.id,
                                                  imageUrl: url,
                                                );
                                            if (!context.mounted) return;
                                            setState(() => _isBusy = false);
                                            DriveOSToast.show(
                                              context,
                                              ok
                                                  ? 'Evidence deleted.'
                                                  : (widget.viewModel
                                                          .errorMessage ??
                                                      'Could not delete evidence'),
                                              type: ok
                                                  ? DriveOSToastType.success
                                                  : DriveOSToastType.error,
                                            );
                                          },
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withAlpha(165),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        size: 13,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                  const SizedBox(height: 16),
                  // Cost breakdown card
                  Builder(
                    builder: (context) {
                      final partsTotal = task.products.fold<double>(
                        0.0,
                        (sum, p) => sum + p.totalAmount,
                      );
                      final laborTotal = (task.totalAmount - partsTotal)
                          .clamp(0.0, double.infinity);
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: DriveOSColors.warmNeutral,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DriveOSColors.borderSlate),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Labor / Service',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  'S/ ${moneyFmt.format(laborTotal)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Spare Parts',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                Text(
                                  'S/ ${moneyFmt.format(partsTotal)}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Task Total',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: DriveOSColors.graphiteText,
                                  ),
                                ),
                                Text(
                                  'S/ ${moneyFmt.format(task.totalAmount)}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: DriveOSColors.primaryBlue,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (!widget.readOnly &&
                      task.status.toUpperCase() != 'COMPLETED') ...[
                    const SizedBox(height: 16),
                    if (task.status.toUpperCase() == 'DOING')
                      DriveOSLiquidButton(
                        expand: true,
                        height: 48,
                        borderRadius: 14,
                        icon: Icons.check_rounded,
                        label: AppLocalizations.of(context).translate(
                          'complete_task',
                        ),
                        onPressed: () {
                          Navigator.of(context).pop();
                          widget.viewModel.completeTask(task.id);
                        },
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            widget.viewModel.startTask(task.id);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: DriveOSColors.primaryBlue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(
                            AppLocalizations.of(context).translate(
                              'start_task',
                            ),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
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

class _TaskMetaRow extends StatelessWidget {
  const _TaskMetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: const TextStyle(
            fontSize: 12.5,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
        ),
      ],
    );
  }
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
