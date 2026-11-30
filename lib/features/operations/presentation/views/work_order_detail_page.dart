import 'package:flutter/material.dart';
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
              subtitle: headerSubtitle,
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
                                readOnly: widget.readOnly,
                                onStart: () => vm.startTask(task.id),
                                onComplete: () => vm.completeTask(task.id),
                                onReopen: () => vm.reopenTask(task.id),
                              ),
                            ),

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
    required this.readOnly,
    required this.onStart,
    required this.onComplete,
    required this.onReopen,
  });

  final WorkOrderTask task;
  final bool readOnly;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final status = task.status.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  task.description,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                task.status,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: DriveOSColors.primaryBlue,
                ),
              ),
            ],
          ),
          if (!readOnly) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (status == 'PENDING')
                  OutlinedButton(
                    onPressed: onStart,
                    child: Text(loc.translate('start_task')),
                  ),
                if (status == 'DOING')
                  FilledButton(
                    onPressed: onComplete,
                    child: Text(loc.translate('complete_task')),
                  ),
                if (status == 'COMPLETED')
                  OutlinedButton(
                    onPressed: onReopen,
                    child: Text(loc.translate('reopen_task')),
                  ),
              ],
            ),
          ],
        ],
      ),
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
