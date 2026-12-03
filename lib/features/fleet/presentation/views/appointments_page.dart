import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_empty_state.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_kanban_tab_bar.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_loading_helpers.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_pull_to_refresh.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/controllers/appointments_view_model.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/views/customer_directory_page.dart';
import 'package:mobile_application_driveos/features/fleet/presentation/widgets/date_strip_selector.dart';

/// Workshop appointments agenda page with status tabs and lifecycle actions.
class AppointmentsPage extends StatefulWidget {
  /// Optional injected [AppointmentsViewModel] for testing.
  final AppointmentsViewModel? viewModel;

  /// Optional explicit branch identifier override.
  final String? branchId;

  /// Creates an [AppointmentsPage].
  const AppointmentsPage({
    super.key,
    this.viewModel,
    this.branchId,
  });

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage>
    with SingleTickerProviderStateMixin {
  static const List<String?> _tabStatuses = [
    null,
    'SCHEDULED',
    'CONFIRMED',
    'COMPLETED',
  ];

  late final AppointmentsViewModel _viewModel;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<AppointmentsViewModel>();
    _tabController = TabController(length: _tabStatuses.length, vsync: this);
    _tabController.addListener(_handleTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.loadAppointments(widget.branchId);
    });
  }

  void _handleTabChanged() {
    if (_tabController.indexIsChanging) return;
    _viewModel.filterByStatus(_tabStatuses[_tabController.index]);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showCreateAppointmentDialog() async {
    final customerController = TextEditingController();
    final vehicleController = TextEditingController();
    final notesController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var selectedDate = _viewModel.selectedDate;
    var selectedTime = const TimeOfDay(hour: 9, minute: 0);
    var isSaving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppLocalizations.of(context)
                                .translate('new_appointment'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: DriveOSColors.graphiteText,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.of(sheetContext).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: customerController,
                        decoration: authInputDecoration(
                          hintText: 'Customer ID',
                          prefixIcon: Icons.person_outline_rounded,
                        ).copyWith(labelText: 'Customer ID'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: vehicleController,
                        decoration: authInputDecoration(
                          hintText: 'Vehicle ID',
                          prefixIcon: Icons.directions_car_outlined,
                        ).copyWith(labelText: 'Vehicle ID'),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: selectedDate,
                                  firstDate: DateTime.now()
                                      .subtract(const Duration(days: 1)),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 90)),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedDate = picked);
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: DriveOSColors.borderSlate,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 18,
                                      color: DriveOSColors.primaryBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                final picked = await showTimePicker(
                                  context: context,
                                  initialTime: selectedTime,
                                );
                                if (picked != null) {
                                  setModalState(() => selectedTime = picked);
                                }
                              },
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: DriveOSColors.borderSlate,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 18,
                                      color: DriveOSColors.primaryBlue,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      selectedTime.format(context),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesController,
                        maxLines: 2,
                        decoration: authInputDecoration(
                          hintText: 'Notes',
                          prefixIcon: Icons.notes_rounded,
                        ).copyWith(labelText: 'Notes'),
                      ),
                      const SizedBox(height: 18),
                      DriveOSLiquidButton(
                        label: AppLocalizations.of(context).translate('save'),
                        expand: true,
                        height: 48,
                        borderRadius: 14,
                        onPressed: () {
                          if (isSaving) return;
                          if (!formKey.currentState!.validate()) return;
                          setModalState(() => isSaving = true);
                          () async {
                            final start = DateTime(
                              selectedDate.year,
                              selectedDate.month,
                              selectedDate.day,
                              selectedTime.hour,
                              selectedTime.minute,
                            );
                            final ok = await _viewModel.scheduleAppointment(
                              customerId: customerController.text,
                              vehicleId: vehicleController.text,
                              scheduledStart: start,
                              scheduledEnd: start.add(const Duration(hours: 1)),
                              notes: notesController.text,
                            );
                            if (!sheetContext.mounted) return;
                            setModalState(() => isSaving = false);
                            if (ok) {
                              Navigator.of(sheetContext).pop();
                            }
                          }();
                        },
                      ),
                    ],
                  ),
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
        final currentAppointments = vm.appointmentsForStatus(vm.statusFilter);

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: currentAppointments.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 84),
                  child: DriveOSPrimaryPillButton(
                    key: const Key('fab_new_appointment'),
                    onPressed: _showCreateAppointmentDialog,
                    icon: Icons.add_rounded,
                    label: loc.translate('new_appointment'),
                  ),
                )
              : null,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('appointments_title'),
              subtitle:
                  '${loc.translate('bay_management_prefix')} · ${vm.activeBranchName}',
              actions: [
                DriveOSLiquidIconButton(
                  tooltip: loc.translate('customer_directory_title'),
                  icon: Icons.people_alt_outlined,
                  onDarkBackground: true,
                  size: 40,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CustomerDirectoryPage(),
                      ),
                    );
                  },
                ),
              ],
            ),
            body: Column(
              children: [
                DateStripSelector(
                  selectedDate: vm.selectedDate,
                  onDateSelected: vm.selectDate,
                ),
                DriveOSKanbanTabBar(
                  controller: _tabController,
                  tabs: [
                    DriveOSKanbanTabItem(
                      label: loc.translate('all_tab'),
                      count: vm.appointmentsForStatus(null).length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('scheduled_status'),
                      count: vm.appointmentsForStatus('SCHEDULED').length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('confirmed_status'),
                      count: vm.appointmentsForStatus('CONFIRMED').length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('completed_status'),
                      count: vm.appointmentsForStatus('COMPLETED').length,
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
                        .map((status) => _buildAppointmentsTab(vm, status, loc))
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

  Widget _buildAppointmentsTab(
    AppointmentsViewModel vm,
    String? status,
    AppLocalizations loc,
  ) {
    final tabAppointments = vm.appointmentsForStatus(status);

    return DriveOSPullToRefresh(
      key: ValueKey('appointments_tab_${status ?? 'all'}'),
      onRefresh: () => vm.loadAppointments(widget.branchId),
      child: DriveOSContentTransition(
        child: vm.isLoading && tabAppointments.isEmpty
            ? const DriveOSSkeletonCardList(
                key: ValueKey('appointments_skeleton'),
              )
            : tabAppointments.isEmpty
                ? LayoutBuilder(
                    key: const ValueKey('appointments_empty'),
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
                                32,
                                24,
                                32,
                                120,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const DriveOSEmptyStateIcon(),
                                  const SizedBox(height: 16),
                                  Text(
                                    loc.translate('no_appointments'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    loc.translate('no_appointments_subtitle'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  DriveOSPrimaryPillButton(
                                    key: const Key('fab_new_appointment'),
                                    label: loc.translate('new_appointment'),
                                    icon: Icons.add_rounded,
                                    onPressed: _showCreateAppointmentDialog,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  )
                : ListView.separated(
                    key: const ValueKey('appointments_list'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                    itemCount: tabAppointments.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final appt = tabAppointments[index];
                      return _AppointmentCard(
                        appointment: appt,
                        onConfirm: () => vm.confirm(appt.id),
                        onCheckIn: () => vm.checkIn(appt.id),
                        onComplete: () => vm.complete(appt.id),
                        onCancel: () => vm.cancelAppointment(appt.id),
                      );
                    },
                  ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.onConfirm,
    required this.onCheckIn,
    required this.onComplete,
    required this.onCancel,
  });

  final Appointment appointment;
  final VoidCallback onConfirm;
  final VoidCallback onCheckIn;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  static Color _statusColor(String status) {
    return switch (status.toUpperCase()) {
      'CONFIRMED' => DriveOSColors.primaryBlue,
      'CHECKED_IN' => DriveOSColors.secondaryTeal,
      'COMPLETED' => DriveOSColors.preventiveGreen,
      'CANCELLED' => DriveOSColors.severityCrimson,
      _ => DriveOSColors.severityAmber,
    };
  }

  static String _statusLabel(String status) {
    return switch (status.toUpperCase()) {
      'SCHEDULED' => 'Scheduled',
      'PENDING' => 'Pending',
      'CONFIRMED' => 'Confirmed',
      'CHECKED_IN' => 'Checked In',
      'IN_PROGRESS' => 'In Progress',
      'COMPLETED' => 'Completed',
      'CANCELLED' || 'CANCELED' => 'Cancelled',
      _ => status
          .split('_')
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
          .join(' '),
    };
  }

  static String _shortRef(String id) {
    final cleaned = id.replaceAll('-', '').trim();
    if (cleaned.isEmpty) return '------';
    final len = cleaned.length < 6 ? cleaned.length : 6;
    return '#${cleaned.substring(0, len).toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final status = appointment.status.toUpperCase();
    final statusColor = _statusColor(status);
    final timeRange =
        '${DateFormat('MMM d, HH:mm').format(appointment.scheduledStart)} - '
        '${DateFormat('HH:mm').format(appointment.scheduledEnd)}';
    final hasNotes =
        appointment.notes != null && appointment.notes!.trim().isNotEmpty;

    return Container(
      key: Key('appointment_card_${appointment.id}'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: DriveOSColors.primaryBlue.withAlpha(18),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: DriveOSColors.primaryBlue.withAlpha(55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.access_time_rounded,
                      size: 13.5,
                      color: DriveOSColors.primaryBlue,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      timeRange,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: DriveOSColors.primaryBlue,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withAlpha(24),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel(appointment.status),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(height: 1, color: DriveOSColors.borderSlate),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: DriveOSColors.warmNeutral,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: DriveOSColors.borderSlate.withAlpha(140),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasNotes
                      ? appointment.notes!.trim()
                      : loc.translate('scheduled_service_fallback'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: hasNotes
                        ? DriveOSColors.graphiteText
                        : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(
                      Icons.directions_car_outlined,
                      size: 14,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Vehicle ${_shortRef(appointment.vehicleId)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: Text(
                        _shortRef(appointment.id),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'monospace',
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (status != 'COMPLETED' && status != 'CANCELLED')
                TextButton.icon(
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded, size: 14),
                  label: Text(loc.translate('cancel_appointment')),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF64748B),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const Spacer(),
              if (status == 'SCHEDULED' || status == 'PENDING')
                FilledButton.icon(
                  onPressed: onConfirm,
                  icon: const Icon(Icons.check_rounded, size: 14),
                  label: Text(loc.translate('confirm_appointment')),
                  style: FilledButton.styleFrom(
                    backgroundColor: DriveOSColors.primaryBlue,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              if (status == 'CONFIRMED') ...[
                DriveOSLiquidButton(
                  onPressed: onCheckIn,
                  icon: Icons.login_rounded,
                  label: loc.translate('checkin_appointment'),
                  height: 34,
                  borderRadius: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                const SizedBox(width: 8),
              ],
              if (status == 'CHECKED_IN' || status == 'CONFIRMED')
                FilledButton.icon(
                  onPressed: onComplete,
                  icon: const Icon(Icons.done_all_rounded, size: 14),
                  label: Text(loc.translate('complete_appointment')),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
