import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_time_picker_sheet.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';
import 'package:mobile_application_driveos/features/customer/presentation/controllers/customer_home_view_model.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';

/// Card displaying a customer's scheduled [appointment] with resolved [branch]
/// and [vehicle] details.
class CustomerUpcomingAppointmentCard extends StatelessWidget {
  /// The scheduled appointment.
  final Appointment appointment;

  /// Optional matching branch from the public catalog.
  final CustomerBranchCatalogItem? branch;

  /// Optional matching customer vehicle.
  final Vehicle? vehicle;

  /// Creates a [CustomerUpcomingAppointmentCard].
  const CustomerUpcomingAppointmentCard({
    super.key,
    required this.appointment,
    this.branch,
    this.vehicle,
  });

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('EEE d MMM, HH:mm');
    final statusUpper = appointment.status.toUpperCase();
    final Color statusColor;
    switch (statusUpper) {
      case 'CONFIRMED':
        statusColor = DriveOSColors.secondaryTeal;
      case 'CANCELLED':
      case 'CANCELED':
        statusColor = DriveOSColors.severityCrimson;
      default:
        statusColor = DriveOSColors.primaryBlue;
    }

    final loc = AppLocalizations.of(context);
    final branchTitle = branch != null
        ? '${branch!.displayTitle} · ${branch!.branchName}'
        : loc.translate('workshop_branch_fallback');
    final vehicleLabel = vehicle != null
        ? '${vehicle!.plate} · ${vehicle!.brand} ${vehicle!.model}'
        : loc.translate('registered_vehicle_fallback');

    return Container(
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
            children: [
              Expanded(
                child: Text(
                  branchTitle,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  statusUpper,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.directions_car_outlined,
                size: 16,
                color: DriveOSColors.primaryBlue,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  vehicleLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: DriveOSColors.graphiteText.withValues(alpha: 0.8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: DriveOSColors.secondaryTeal,
              ),
              const SizedBox(width: 6),
              Text(
                dateFmt.format(appointment.scheduledStart.toLocal()),
                style: TextStyle(
                  fontSize: 12.5,
                  color: DriveOSColors.graphiteText.withValues(alpha: 0.72),
                ),
              ),
            ],
          ),
          if (appointment.notes != null && appointment.notes!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              appointment.notes!,
              style: TextStyle(
                fontSize: 12.5,
                color: DriveOSColors.graphiteText.withValues(alpha: 0.65),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Opens the modal bottom sheet for registering a new customer vehicle.
Future<Vehicle?> showCustomerAddVehicleSheet(
  BuildContext context,
  CustomerHomeViewModel vm,
) {
  return showModalBottomSheet<Vehicle?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _VehicleFormSheet(vm: vm),
  );
}

/// Opens the modal bottom sheet for editing an existing customer [vehicle].
Future<Vehicle?> showCustomerEditVehicleSheet(
  BuildContext context,
  CustomerHomeViewModel vm,
  Vehicle vehicle,
) {
  return showModalBottomSheet<Vehicle?>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _VehicleFormSheet(vm: vm, existingVehicle: vehicle),
  );
}

class _VehicleFormSheet extends StatefulWidget {
  final CustomerHomeViewModel vm;
  final Vehicle? existingVehicle;

  const _VehicleFormSheet({required this.vm, this.existingVehicle});

  @override
  State<_VehicleFormSheet> createState() => _VehicleFormSheetState();
}

class _VehicleFormSheetState extends State<_VehicleFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plateController;
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _vinController;

  bool get _isEditing => widget.existingVehicle != null;

  @override
  void initState() {
    super.initState();
    final v = widget.existingVehicle;
    _plateController = TextEditingController(text: v?.plate ?? '');
    _brandController = TextEditingController(text: v?.brand ?? '');
    _modelController = TextEditingController(text: v?.model ?? '');
    _yearController = TextEditingController(
      text: (v?.year ?? DateTime.now().year).toString(),
    );
    _vinController = TextEditingController(text: v?.vin ?? '');
  }

  @override
  void dispose() {
    _plateController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _vinController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final year = int.tryParse(_yearController.text.trim()) ?? DateTime.now().year;
    final Vehicle? result;
    if (_isEditing) {
      result = await widget.vm.updateVehicle(
        vehicleId: widget.existingVehicle!.id,
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        year: year,
        vin: _vinController.text.trim().toUpperCase(),
      );
    } else {
      result = await widget.vm.addVehicle(
        plate: _plateController.text.trim().toUpperCase(),
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        year: year,
        vin: _vinController.text.trim().toUpperCase(),
      );
    }
    if (!mounted) return;
    if (result != null) {
      Navigator.of(context).pop(result);
    } else {
      DriveOSToast.show(
        context,
        widget.vm.errorMessage ??
            (_isEditing
                ? 'Unable to update vehicle.'
                : 'Unable to register vehicle.'),
        type: DriveOSToastType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, bottomInset + 24),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing
                    ? loc.translate('edit_vehicle')
                    : loc.translate('register_vehicle'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: DriveOSColors.graphiteText,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _plateController,
                enabled: !_isEditing,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  labelText: loc.translate('license_plate'),
                  hintText: 'ABC-123',
                  helperText: _isEditing
                      ? loc.translate('plate_immutable_hint')
                      : null,
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? loc.translate('required_field')
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _brandController,
                      decoration: InputDecoration(
                        labelText: loc.translate('vehicle_brand'),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? loc.translate('required_field')
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _modelController,
                      decoration: InputDecoration(
                        labelText: loc.translate('vehicle_model'),
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? loc.translate('required_field')
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _yearController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: loc.translate('vehicle_year'),
                      ),
                      validator: (v) {
                        final year = int.tryParse(v?.trim() ?? '');
                        if (year == null || year < 1950 || year > 2100) {
                          return loc.translate('invalid_year');
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _vinController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: loc.translate('vehicle_vin'),
                      ),
                      validator: (v) => (v == null || v.trim().length < 6)
                          ? loc.translate('invalid_vin')
                          : null,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ListenableBuilder(
                listenable: widget.vm,
                builder: (context, _) => FilledButton(
                  onPressed: widget.vm.isRegisteringVehicle ? null : _submit,
                  child: widget.vm.isRegisteringVehicle
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(loc.translate('save_vehicle')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens the modal bottom sheet for scheduling a customer workshop appointment.
Future<void> showCustomerScheduleAppointmentSheet(
  BuildContext context,
  CustomerHomeViewModel vm,
) async {
  if (vm.vehicles.isEmpty) return;
  final loc = AppLocalizations.of(context);
  final branches = vm.branches;
  var selectedBranchId = branches.isNotEmpty
      ? branches.first.branchId
      : vm.activeBranchId;
  var selectedVehicle = vm.vehicles.first;
  var selectedDate = DateTime.now().add(const Duration(days: 1));
  var selectedTime = const TimeOfDay(hour: 9, minute: 0);
  EffectiveAvailability? availability;
  final branchController = TextEditingController(text: selectedBranchId);
  final notesController = TextEditingController();

  TimeOfDay? parseTime(String? raw) {
    if (raw == null || !raw.contains(':')) return null;
    final parts = raw.split(':');
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return TimeOfDay(hour: h, minute: m);
  }

  Future<void> refreshAvailability(StateSetter setModalState) async {
    final targetBranchId =
        branches.isNotEmpty ? selectedBranchId : branchController.text.trim();
    if (targetBranchId.isEmpty) return;
    final dateStr =
        '${selectedDate.year.toString().padLeft(4, '0')}-'
        '${selectedDate.month.toString().padLeft(2, '0')}-'
        '${selectedDate.day.toString().padLeft(2, '0')}';
    final result = await vm.checkAvailability(
      branchId: targetBranchId,
      date: dateStr,
    );
    setModalState(() => availability = result);
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setModalState) {
        final isClosed = availability != null && !availability!.open;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(sheetCtx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  loc.translate('book_appointment'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: DriveOSColors.graphiteText,
                  ),
                ),
                const SizedBox(height: 16),
                if (branches.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: selectedBranchId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Workshop Branch',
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
                      if (value != null) {
                        setModalState(() => selectedBranchId = value);
                        refreshAvailability(setModalState);
                      }
                    },
                  )
                else
                  TextField(
                    controller: branchController,
                    decoration: const InputDecoration(labelText: 'Branch ID'),
                    onChanged: (_) => refreshAvailability(setModalState),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<Vehicle>(
                  initialValue: selectedVehicle,
                  decoration: InputDecoration(
                    labelText: loc.translate('customer_vehicles_tab'),
                  ),
                  items: vm.vehicles
                      .map(
                        (v) => DropdownMenuItem(
                          value: v,
                          child: Text('${v.brand} ${v.model} (${v.plate})'),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setModalState(() => selectedVehicle = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('btn_booking_date'),
                        icon: const Icon(Icons.calendar_today_rounded),
                        label: Text(
                          '${selectedDate.year}-'
                          '${selectedDate.month.toString().padLeft(2, '0')}-'
                          '${selectedDate.day.toString().padLeft(2, '0')}',
                        ),
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: sheetCtx,
                            initialDate: selectedDate,
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(
                              const Duration(days: 90),
                            ),
                          );
                          if (picked != null) {
                            setModalState(() => selectedDate = picked);
                            await refreshAvailability(setModalState);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('btn_booking_time'),
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text(
                          '${selectedTime.hour.toString().padLeft(2, '0')}:'
                          '${selectedTime.minute.toString().padLeft(2, '0')}',
                        ),
                        onPressed: isClosed
                            ? null
                            : () async {
                                final picked = await showDriveOSTimePickerSheet(
                                  sheetCtx,
                                  initialTime: selectedTime,
                                  minimumTime: parseTime(availability?.openTime),
                                  maximumTime: parseTime(
                                    availability?.closeTime,
                                  ),
                                );
                                if (picked != null) {
                                  setModalState(() => selectedTime = picked);
                                }
                              },
                      ),
                    ),
                  ],
                ),
                if (isClosed) ...[
                  const SizedBox(height: 8),
                  Text(
                    availability?.reason ??
                        loc.translate('branch_closed_on_date'),
                    style: const TextStyle(
                      color: DriveOSColors.severityCrimson,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('btn_submit_booking'),
                  onPressed: isClosed
                      ? null
                      : () async {
                          final targetBranchId = branches.isNotEmpty
                              ? selectedBranchId
                              : branchController.text.trim();
                          final start = DateTime(
                            selectedDate.year,
                            selectedDate.month,
                            selectedDate.day,
                            selectedTime.hour,
                            selectedTime.minute,
                          );
                          final ok = await vm.bookAppointment(
                            branchId: targetBranchId,
                            vehicleId: selectedVehicle.id,
                            scheduledStart: start,
                            scheduledEnd: start.add(const Duration(hours: 1)),
                            notes: notesController.text,
                          );
                          if (ok && sheetCtx.mounted) {
                            Navigator.of(sheetCtx).pop();
                            if (context.mounted) {
                              DriveOSToast.show(
                                context,
                                loc.translate('appointment_booked'),
                                type: DriveOSToastType.success,
                              );
                            }
                          }
                        },
                  child: Text(loc.translate('confirm')),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
