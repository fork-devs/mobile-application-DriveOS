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

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppLocalizations.of(context).translate('new_appointment')),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: customerController,
                decoration: const InputDecoration(labelText: 'Customer ID'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: vehicleController,
                decoration: const InputDecoration(labelText: 'Vehicle ID'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: notesController,
                decoration: const InputDecoration(labelText: 'Notes'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(AppLocalizations.of(context).translate('cancel')),
          ),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final now = DateTime.now().add(const Duration(hours: 1));
              final ok = await _viewModel.scheduleAppointment(
                customerId: customerController.text,
                vehicleId: vehicleController.text,
                scheduledStart: now,
                scheduledEnd: now.add(const Duration(hours: 1)),
                notes: notesController.text,
              );
              if (ok && dialogContext.mounted) {
                Navigator.of(dialogContext).pop();
              }
            },
            child: Text(AppLocalizations.of(context).translate('save')),
          ),
        ],
      ),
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

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final status = appointment.status.toUpperCase();
    final statusColor = _statusColor(status);
    final timeRange =
        '${DateFormat('MMM d, HH:mm').format(appointment.scheduledStart)} - '
        '${DateFormat('HH:mm').format(appointment.scheduledEnd)}';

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
              const Icon(
                Icons.access_time_rounded,
                size: 15,
                color: Color(0xFF64748B),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  timeRange,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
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
                  appointment.status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (appointment.notes != null && appointment.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              appointment.notes!,
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF475569),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (status == 'SCHEDULED' || status == 'PENDING')
                OutlinedButton(
                  onPressed: onConfirm,
                  child: Text(loc.translate('confirm_appointment')),
                ),
              if (status == 'CONFIRMED')
                OutlinedButton(
                  onPressed: onCheckIn,
                  child: Text(loc.translate('checkin_appointment')),
                ),
              if (status == 'CHECKED_IN' || status == 'CONFIRMED')
                FilledButton(
                  onPressed: onComplete,
                  child: Text(loc.translate('complete_appointment')),
                ),
              if (status != 'COMPLETED' && status != 'CANCELLED')
                TextButton(
                  onPressed: onCancel,
                  child: Text(loc.translate('cancel_appointment')),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
