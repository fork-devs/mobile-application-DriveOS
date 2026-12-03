import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_time_picker_sheet.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/customer/presentation/controllers/customer_home_view_model.dart';

/// Full-screen appointment booking flow for customers.
///
/// Allows selecting a workshop branch from `GET /api/v1/branches/catalog`,
/// picking a registered vehicle, and choosing a date/time strictly validated
/// against `GET /api/v1/branches/{branchId}/availability`.
class CustomerScheduleAppointmentPage extends StatefulWidget {
  /// Customer portal ViewModel providing branches, vehicles, availability,
  /// and booking mutation.
  final CustomerHomeViewModel viewModel;

  /// Creates a [CustomerScheduleAppointmentPage].
  const CustomerScheduleAppointmentPage({super.key, required this.viewModel});

  @override
  State<CustomerScheduleAppointmentPage> createState() =>
      _CustomerScheduleAppointmentPageState();
}

class _CustomerScheduleAppointmentPageState
    extends State<CustomerScheduleAppointmentPage> {
  String? _selectedBranchId;
  String? _selectedVehicleId;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 9, minute: 0);
  EffectiveAvailability? _availability;
  bool _checkingAvailability = false;
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final branches = widget.viewModel.branches;
    if (branches.isNotEmpty) {
      _selectedBranchId = branches.first.branchId;
    }
    if (widget.viewModel.vehicles.isNotEmpty) {
      _selectedVehicleId = widget.viewModel.vehicles.first.id;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAvailability();
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  TimeOfDay? _parseTime(String? raw) {
    if (raw == null || !raw.contains(':')) return null;
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  int _toMinutes(TimeOfDay t) => (t.hour * 60) + t.minute;

  String _formatTimeOfDay(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}';

  bool get _isClosed => _availability != null && !_availability!.open;

  bool get _isOutsideHours {
    final avail = _availability;
    if (avail == null || !avail.open) return false;
    final open = _parseTime(avail.openTime);
    final close = _parseTime(avail.closeTime);
    final selectedMin = _toMinutes(_selectedTime);
    if (open != null && selectedMin < _toMinutes(open)) return true;
    if (close != null && selectedMin >= _toMinutes(close)) return true;
    return false;
  }

  Future<void> _refreshAvailability() async {
    final branchId = _selectedBranchId;
    if (branchId == null || branchId.isEmpty) return;

    setState(() => _checkingAvailability = true);
    final dateStr =
        '${_selectedDate.year.toString().padLeft(4, '0')}-'
        '${_selectedDate.month.toString().padLeft(2, '0')}-'
        '${_selectedDate.day.toString().padLeft(2, '0')}';
    final result = await widget.viewModel.checkAvailability(
      branchId: branchId,
      date: dateStr,
    );
    if (!mounted) return;
    setState(() {
      _availability = result;
      _checkingAvailability = false;
      if (result != null && result.open) {
        final open = _parseTime(result.openTime);
        final close = _parseTime(result.closeTime);
        final selectedMin = _toMinutes(_selectedTime);
        if (open != null && selectedMin < _toMinutes(open)) {
          _selectedTime = open;
        } else if (close != null && selectedMin >= _toMinutes(close)) {
          _selectedTime = open ?? const TimeOfDay(hour: 9, minute: 0);
        }
      }
    });
  }

  Future<void> _submit() async {
    final branchId = _selectedBranchId;
    final vehicleId = _selectedVehicleId;
    if (branchId == null ||
        branchId.isEmpty ||
        vehicleId == null ||
        vehicleId.isEmpty ||
        _isClosed ||
        _isOutsideHours) {
      return;
    }

    final loc = AppLocalizations.of(context);
    final start = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    final ok = await widget.viewModel.bookAppointment(
      branchId: branchId,
      vehicleId: vehicleId,
      scheduledStart: start,
      scheduledEnd: start.add(const Duration(hours: 1)),
      notes: _notesController.text,
    );
    if (!mounted) return;
    if (ok) {
      DriveOSToast.show(
        context,
        loc.translate('appointment_booked'),
        type: DriveOSToastType.success,
      );
      Navigator.of(context).pop(true);
    } else {
      DriveOSToast.show(
        context,
        widget.viewModel.errorMessage ?? 'Unable to schedule appointment.',
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final branches = widget.viewModel.branches;
        final vehicles = widget.viewModel.vehicles;
        if ((_selectedBranchId == null ||
                !branches.any((b) => b.branchId == _selectedBranchId)) &&
            branches.isNotEmpty) {
          _selectedBranchId = branches.first.branchId;
        }
        if ((_selectedVehicleId == null ||
                !vehicles.any((v) => v.id == _selectedVehicleId)) &&
            vehicles.isNotEmpty) {
          _selectedVehicleId = vehicles.first.id;
        }

        final canSubmit =
            branches.isNotEmpty &&
            vehicles.isNotEmpty &&
            _selectedBranchId != null &&
            _selectedVehicleId != null &&
            !_isClosed &&
            !_isOutsideHours &&
            !widget.viewModel.isSchedulingAppointment;

        final openTime = _parseTime(_availability?.openTime);
        final closeTime = _parseTime(_availability?.closeTime);

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('book_appointment'),
              subtitle: loc.translate('schedule_apt_subtitle'),
              showBackButton: true,
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                // Branch selector card
                _SectionCard(
                  icon: Icons.storefront_outlined,
                  title: loc.translate('workshop_branch'),
                  child: branches.isEmpty
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              loc.translate('no_branches_available'),
                              style: TextStyle(
                                fontSize: 13,
                                color: DriveOSColors.graphiteText.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: widget.viewModel.isLoading
                                  ? null
                                  : widget.viewModel.load,
                              icon: const Icon(Icons.refresh_rounded, size: 17),
                              label: Text(loc.translate('reload_branches')),
                            ),
                          ],
                        )
                      : DropdownButtonFormField<String>(
                          key: const Key('dropdown_booking_branch'),
                          initialValue: _selectedBranchId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: loc.translate('select_branch'),
                          ),
                          items: branches
                              .map(
                                (b) => DropdownMenuItem(
                                  value: b.branchId,
                                  child: Text(
                                    '${b.displayTitle} · ${b.branchName}',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _selectedBranchId = value);
                            _refreshAvailability();
                          },
                        ),
                ),
                const SizedBox(height: 14),

                // Vehicle selector card
                _SectionCard(
                  icon: Icons.directions_car_outlined,
                  title: loc.translate('customer_vehicles_tab'),
                  child: DropdownButtonFormField<String>(
                    key: const Key('dropdown_booking_vehicle'),
                    initialValue: _selectedVehicleId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: loc.translate('select_vehicle'),
                    ),
                    items: vehicles
                        .map(
                          (v) => DropdownMenuItem<String>(
                            value: v.id,
                            child: Text(
                              '${v.brand} ${v.model} (${v.plate})',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _selectedVehicleId = value);
                      }
                    },
                  ),
                ),
                const SizedBox(height: 14),

                // Date & Time card with operating hours validation
                _SectionCard(
                  icon: Icons.schedule_rounded,
                  title: loc.translate('date_and_time'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('btn_booking_date'),
                              icon: const Icon(Icons.calendar_today_rounded),
                              label: Text(
                                '${_selectedDate.year}-'
                                '${_selectedDate.month.toString().padLeft(2, '0')}-'
                                '${_selectedDate.day.toString().padLeft(2, '0')}',
                              ),
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: _selectedDate,
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now().add(
                                    const Duration(days: 90),
                                  ),
                                );
                                if (picked != null) {
                                  setState(() => _selectedDate = picked);
                                  await _refreshAvailability();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('btn_booking_time'),
                              icon: const Icon(Icons.schedule_rounded),
                              label: Text(_formatTimeOfDay(_selectedTime)),
                              onPressed: _isClosed
                                  ? null
                                  : () async {
                                      final picked =
                                          await showDriveOSTimePickerSheet(
                                            context,
                                            initialTime: _selectedTime,
                                            minimumTime: openTime,
                                            maximumTime: closeTime,
                                          );
                                      if (picked != null) {
                                        setState(() => _selectedTime = picked);
                                      }
                                    },
                            ),
                          ),
                        ],
                      ),
                      if (_checkingAvailability) ...[
                        const SizedBox(height: 10),
                        const LinearProgressIndicator(minHeight: 3),
                      ] else if (_isClosed) ...[
                        const SizedBox(height: 10),
                        _AvailabilityBanner(
                          isError: true,
                          text:
                              _availability?.reason ??
                              loc.translate('branch_closed_on_date'),
                        ),
                      ] else if (_isOutsideHours) ...[
                        const SizedBox(height: 10),
                        _AvailabilityBanner(
                          isError: true,
                          text:
                              '${loc.translate('outside_hours_prefix')} '
                              '(${openTime != null ? _formatTimeOfDay(openTime) : '--:--'}'
                              ' - '
                              '${closeTime != null ? _formatTimeOfDay(closeTime) : '--:--'}).',
                        ),
                      ] else if (_availability != null &&
                          openTime != null &&
                          closeTime != null) ...[
                        const SizedBox(height: 10),
                        _AvailabilityBanner(
                          isError: false,
                          text:
                              '${loc.translate('workshop_hours_prefix')}: ${_formatTimeOfDay(openTime)} - ${_formatTimeOfDay(closeTime)}',
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Notes card
                _SectionCard(
                  icon: Icons.notes_rounded,
                  title: loc.translate('visit_notes'),
                  child: TextField(
                    controller: _notesController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: loc.translate('visit_notes_hint'),
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                DriveOSPrimaryPillButton(
                  key: const Key('btn_submit_booking'),
                  label: widget.viewModel.isSchedulingAppointment
                      ? loc.translate('scheduling_progress')
                      : loc.translate('confirm'),
                  icon: Icons.check_circle_outline_rounded,
                  onPressed: canSubmit ? _submit : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: DriveOSColors.borderSlate),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: DriveOSColors.primaryBlue),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AvailabilityBanner extends StatelessWidget {
  final bool isError;
  final String text;

  const _AvailabilityBanner({required this.isError, required this.text});

  @override
  Widget build(BuildContext context) {
    final color = isError
        ? DriveOSColors.severityCrimson
        : DriveOSColors.secondaryTeal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
