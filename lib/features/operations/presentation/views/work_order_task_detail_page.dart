import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_photo_gallery_viewer.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/operations/domain/operations_domain.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_order_detail_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/widgets/spare_part_picker_sheet.dart';

/// Full-screen detail view for managing a single [WorkOrderTask], including
/// mechanic assignment, spare parts dispatch, photographic evidence, and
/// execution transitions.
class WorkOrderTaskDetailPage extends StatefulWidget {
  /// Parent work order ViewModel holding live task and catalog state.
  final WorkOrderDetailViewModel viewModel;

  /// Identifier of the task being displayed.
  final String taskId;

  /// Whether editing actions are disabled (read-only customer view).
  final bool readOnly;

  /// Creates a [WorkOrderTaskDetailPage].
  const WorkOrderTaskDetailPage({
    super.key,
    required this.viewModel,
    required this.taskId,
    this.readOnly = false,
  });

  @override
  State<WorkOrderTaskDetailPage> createState() =>
      _WorkOrderTaskDetailPageState();
}

class _WorkOrderTaskDetailPageState extends State<WorkOrderTaskDetailPage> {
  bool _isBusy = false;

  WorkOrderTask? get _currentTask =>
      widget.viewModel.tasks.where((t) => t.id == widget.taskId).firstOrNull;

  Future<void> _editDescription(WorkOrderTask task) async {
    final updated = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _EditTaskSheetContent(initialDescription: task.description),
    );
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
    final confirm = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      color: DriveOSColors.severityCrimson.withAlpha(20),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: DriveOSColors.severityCrimson,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Delete Task',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        Text(
                          'This action cannot be undone',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: DriveOSColors.warmNeutral,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: DriveOSColors.borderSlate),
                ),
                child: Text(
                  task.description,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => Navigator.of(ctx).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: DriveOSColors.severityCrimson,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text(
                        'Delete',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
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

  Future<void> _openSparePartPicker(WorkOrderTask task) async {
    final attachedIds = task.products.map((p) => p.productId).toSet();
    await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SparePartPickerSheet(
        loadProducts: () async {
          if (widget.viewModel.branchProducts.isNotEmpty) {
            return widget.viewModel.branchProducts;
          }
          final branchId = widget.viewModel.order?.branchId ??
              widget.viewModel.sessionStorage?.activeBranchId ??
              '';
          if (widget.viewModel.manageProducts != null &&
              branchId.isNotEmpty) {
            final loaded = await widget.viewModel.manageProducts!.listByBranch(
              branchId: branchId,
            );
            widget.viewModel.branchProducts = loaded;
            return loaded;
          }
          return widget.viewModel.branchProducts;
        },
        attachedProductIds: attachedIds,
        onDispatch: (product, quantity) async {
          final ok = await widget.viewModel.addTaskProduct(
            taskId: task.id,
            productId: product.id,
            quantity: quantity,
            unitPrice: product.salePrice,
          );
          if (ok) return null;
          return widget.viewModel.errorMessage ?? 'Could not add spare part';
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final moneyFmt = NumberFormat('#,##0.00', 'en_US');
    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');

    return AnimatedBuilder(
      animation: widget.viewModel,
      builder: (context, _) {
        final task = _currentTask;
        final order = widget.viewModel.order;

        if (task == null) {
          return Scaffold(
            backgroundColor: DriveOSColors.warmNeutral,
            body: DriveOSCollapsibleHeaderBody(
              header: const DriveOSPageHeader(
                title: 'Task Detail',
                showBackButton: true,
              ),
              body: const Center(
                child: Text(
                  'Task not found.',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
            ),
          );
        }

        final statusUpper = task.status.toUpperCase();
        final isCompleted = statusUpper == 'COMPLETED';
        final isDoing = statusUpper == 'DOING';
        final canExecute = widget.viewModel.canExecuteTask(task);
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

        final partsTotal = task.products.fold<double>(
          0.0,
          (sum, p) => sum + p.totalAmount,
        );
        final laborTotal = (task.totalAmount - partsTotal).clamp(
          0.0,
          double.infinity,
        );

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: 'Task Detail',
              subtitle: order?.number,
              showBackButton: true,
              actions: [
                if (!widget.readOnly) ...[
                  DriveOSLiquidIconButton(
                    tooltip: 'Edit task',
                    icon: Icons.edit_outlined,
                    onDarkBackground: true,
                    size: 38,
                    onPressed: _isBusy ? () {} : () => _editDescription(task),
                  ),
                  const SizedBox(width: 8),
                  DriveOSLiquidIconButton(
                    tooltip: 'Delete task',
                    icon: Icons.delete_outline_rounded,
                    onDarkBackground: true,
                    size: 38,
                    onPressed: _isBusy ? () {} : () => _confirmDeleteTask(task),
                  ),
                ],
              ],
            ),
            body: DriveOSPullToRefresh(
              onRefresh: () => order != null
                  ? widget.viewModel.loadOrder(order.orderId)
                  : Future.value(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                children: [
                  // Task Status & Summary Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: DriveOSColors.borderSlate),
                    ),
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
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          task.description,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Grouped Metadata & Mechanic Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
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
                          const Divider(height: 20),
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
                              fillColor: DriveOSColors.warmNeutral,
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

                  // Spare Parts Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'SPARE PARTS (${task.products.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      if (!widget.readOnly && !isCompleted)
                        TextButton.icon(
                          onPressed: _isBusy
                              ? null
                              : () => _openSparePartPicker(task),
                          style: TextButton.styleFrom(
                            foregroundColor: DriveOSColors.primaryBlue,
                            backgroundColor:
                                DriveOSColors.primaryBlue.withAlpha(18),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text(
                            'Add part',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (task.products.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: const Text(
                        'No spare parts attached to this task.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    ...task.products.map((product) {
                      final resolved = widget.viewModel.resolveProduct(
                        product.productId,
                      );
                      final resolvedName =
                          resolved?.name ?? product.productName ?? 'Spare part';
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: DriveOSColors.borderSlate),
                        ),
                        child: Row(
                          children: [
                            _TaskPartThumb(imageUrl: resolved?.imageUrl),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    resolvedName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      _TaskApprovalBadge(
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
                            if (!widget.readOnly && !isCompleted) ...[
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
                  const SizedBox(height: 18),

                  // Task Evidence Section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'TASK EVIDENCE (${task.evidenceImages.length})',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      if (!widget.readOnly && !isCompleted)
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
                  const SizedBox(height: 8),
                  if (task.evidenceImages.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: const Text(
                        'No task evidence photos yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 96,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: task.evidenceImages.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 10),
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
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    url,
                                    width: 96,
                                    height: 96,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      width: 96,
                                      height: 96,
                                      color: Colors.white,
                                      child: const Icon(
                                        Icons.broken_image_outlined,
                                        color: Color(0xFF94A3B8),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (!widget.readOnly && !isCompleted)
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
                  const SizedBox(height: 18),

                  // Cost Breakdown Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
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
                        const Divider(height: 18),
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
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Execution Actions
                  if (!widget.readOnly &&
                      !isCompleted &&
                      !widget.viewModel.isOrderExecutable) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: DriveOSColors.severityAmber.withAlpha(24),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: DriveOSColors.severityAmber.withAlpha(90),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.lock_clock_outlined,
                            size: 18,
                            color: Color(0xFFB45309),
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Order must be approved (IN_PROGRESS) before starting or completing tasks.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else if (!widget.readOnly &&
                      !isCompleted &&
                      widget.viewModel.isOrderExecutable &&
                      canExecute) ...[
                    const SizedBox(height: 20),
                    if (isDoing)
                      DriveOSLiquidButton(
                        expand: true,
                        height: 48,
                        borderRadius: 14,
                        icon: Icons.check_rounded,
                        label: loc.translate('complete_task'),
                        onPressed: () => widget.viewModel.completeTask(task.id),
                      )
                    else
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => widget.viewModel.startTask(task.id),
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
                            loc.translate('start_task'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ] else if (!widget.readOnly &&
                      isCompleted &&
                      widget.viewModel.isSupervisorOrAdmin) ...[
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => widget.viewModel.reopenTask(task.id),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: Text(loc.translate('reopen_task')),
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

class _TaskPartThumb extends StatelessWidget {
  const _TaskPartThumb({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final url = imageUrl?.trim();
    if (url != null && url.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: 36,
          height: 36,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _fallback(),
        ),
      );
    }
    return _fallback();
  }

  Widget _fallback() => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(
      color: DriveOSColors.primaryBlue.withAlpha(14),
      borderRadius: BorderRadius.circular(8),
    ),
    child: const Icon(
      Icons.inventory_2_outlined,
      size: 18,
      color: DriveOSColors.primaryBlue,
    ),
  );
}

class _TaskApprovalBadge extends StatelessWidget {
  const _TaskApprovalBadge({required this.status});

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

class _EditTaskSheetContent extends StatefulWidget {
  const _EditTaskSheetContent({required this.initialDescription});

  final String initialDescription;

  @override
  State<_EditTaskSheetContent> createState() => _EditTaskSheetContentState();
}

class _EditTaskSheetContentState extends State<_EditTaskSheetContent> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialDescription);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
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
                      Icons.edit_outlined,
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
                          'Edit Task',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        Text(
                          'Update task description',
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
                controller: _controller,
                maxLines: 3,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Description',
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
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 18),
              DriveOSLiquidButton(
                expand: true,
                height: 48,
                borderRadius: 14,
                icon: Icons.check_rounded,
                label: 'Save Changes',
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.of(context).pop(_controller.text.trim());
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
