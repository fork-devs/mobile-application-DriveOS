import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_photo_gallery_viewer.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_top_progress_bar.dart';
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

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final order = vm.order;

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          appBar: AppBar(
            title: Text(order?.number ?? loc.translate('work_order_detail')),
            actions: [
              if (!widget.readOnly &&
                  order != null &&
                  order.status.toUpperCase() != 'COMPLETED')
                TextButton(
                  onPressed: vm.completeWorkOrder,
                  child: Text(loc.translate('complete_order')),
                ),
            ],
          ),
          floatingActionButton: !widget.readOnly && order != null
              ? FloatingActionButton.extended(
                  onPressed: _showAddTaskDialog,
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(loc.translate('add_task')),
                )
              : null,
          body: Column(
            children: [
              DriveOSTopProgressBar(isLoading: vm.isLoading),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () => vm.loadOrder(widget.workOrderId),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                    children: [
                      if (vm.errorMessage != null)
                        AuthErrorBanner(message: vm.errorMessage!),
                      if (order != null) ...[
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: DriveOSColors.borderSlate),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    order.number,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: DriveOSColors.primaryBlue,
                                    ),
                                  ),
                                  Text(
                                    order.status,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                ],
                              ),
                              if (order.diagnosis != null &&
                                  order.diagnosis!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  order.diagnosis!,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: DriveOSColors.graphiteText
                                        .withValues(alpha: 0.75),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          loc.translate('tasks_section'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        const SizedBox(height: 10),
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
                        if (vm.evidences.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          Text(
                            loc.translate('evidences_section'),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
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
                                borderRadius: BorderRadius.circular(12),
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
                                    borderRadius: BorderRadius.circular(12),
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
            ],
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
