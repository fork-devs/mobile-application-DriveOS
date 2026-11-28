import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_skeleton.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_time_picker_sheet.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/core/application/core_application.dart';
import 'package:mobile_application_driveos/features/core/domain/core_domain.dart';

/// Workshop administrator screen for managing weekly operating hours and
/// holiday/special-date exceptions.
class OperatingHoursPage extends StatefulWidget {
  /// Target branch identifier.
  final String branchId;

  /// Optional parent workshop identifier for workshop-level defaults.
  final String? workshopId;

  /// Optional injected [ManageOperatingHours] use case for testing.
  final ManageOperatingHours? manageOperatingHours;

  /// Creates an [OperatingHoursPage].
  const OperatingHoursPage({
    super.key,
    required this.branchId,
    this.workshopId,
    this.manageOperatingHours,
  });

  @override
  State<OperatingHoursPage> createState() => _OperatingHoursPageState();
}

class _OperatingHoursPageState extends State<OperatingHoursPage> {
  static const Map<String, String> _dayKeys = {
    'MONDAY': 'weekday_monday',
    'TUESDAY': 'weekday_tuesday',
    'WEDNESDAY': 'weekday_wednesday',
    'THURSDAY': 'weekday_thursday',
    'FRIDAY': 'weekday_friday',
    'SATURDAY': 'weekday_saturday',
    'SUNDAY': 'weekday_sunday',
  };

  late final ManageOperatingHours? _useCase;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _workshopScope = false;

  List<OperatingHoursDay> _days = const [];
  List<OperatingHoursException> _exceptions = const [];

  bool get _hasWorkshop =>
      widget.workshopId != null && widget.workshopId!.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _useCase = widget.manageOperatingHours ??
        (getIt.isRegistered<ManageOperatingHours>()
            ? getIt<ManageOperatingHours>()
            : null);
    _load();
  }

  Future<void> _load() async {
    if (_useCase == null) {
      setState(() => _isLoading = false);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final daysFuture = (_workshopScope && _hasWorkshop)
          ? _useCase.getWorkshopOperatingHours(widget.workshopId!)
          : _useCase.getBranchOperatingHours(widget.branchId);
      final excFuture = (_workshopScope && _hasWorkshop)
          ? _useCase.getWorkshopExceptions(widget.workshopId!)
          : _useCase.getBranchExceptions(widget.branchId);
      final results = await Future.wait([daysFuture, excFuture]);
      final fetchedDays = results[0] as List<OperatingHoursDay>;
      if (!mounted) return;
      setState(() {
        _days = fetchedDays.isNotEmpty
            ? fetchedDays
            : OperatingHoursDay.weekdayKeys
                .map(
                  (d) => OperatingHoursDay(
                    dayOfWeek: d,
                    active: d != 'SUNDAY',
                    openTime: d != 'SUNDAY' ? '08:00:00' : null,
                    closeTime: d != 'SUNDAY' ? '18:00:00' : null,
                  ),
                )
                .toList();
        _exceptions = results[1] as List<OperatingHoursException>;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      DriveOSToast.show(
        context,
        error.toString().replaceFirst('Exception: ', ''),
        type: DriveOSToastType.error,
      );
    }
  }

  TimeOfDay _parseTime(String? raw, TimeOfDay fallback) {
    if (raw == null || raw.isEmpty) return fallback;
    final parts = raw.split(':');
    if (parts.length < 2) return fallback;
    final hour = int.tryParse(parts[0]) ?? fallback.hour;
    final minute = int.tryParse(parts[1]) ?? fallback.minute;
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
  }

  String _formatTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:00';

  String _shortTime(String? raw, String fallback) {
    if (raw == null || raw.isEmpty) return fallback;
    return raw.length >= 5 ? raw.substring(0, 5) : raw;
  }

  Future<void> _saveSchedule() async {
    if (_useCase == null) return;
    setState(() => _isSaving = true);
    try {
      if (_workshopScope && _hasWorkshop) {
        _days = await _useCase.replaceWorkshopOperatingHours(
          workshopId: widget.workshopId!,
          schedule: _days,
        );
      } else {
        _days = await _useCase.replaceBranchOperatingHours(
          branchId: widget.branchId,
          schedule: _days,
        );
      }
      if (!mounted) return;
      setState(() => _isSaving = false);
      DriveOSToast.show(
        context,
        AppLocalizations.of(context).translate('save'),
        type: DriveOSToastType.success,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      DriveOSToast.show(
        context,
        error.toString().replaceFirst('Exception: ', ''),
        type: DriveOSToastType.error,
      );
    }
  }

  Future<void> _resetToWorkshop() async {
    if (_useCase == null) return;
    setState(() => _isSaving = true);
    try {
      await _useCase.resetBranchOperatingHours(widget.branchId);
      await _load();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showAddExceptionDialog() async {
    final now = DateTime.now();
    var selectedDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    final reasonController = TextEditingController();
    var closed = true;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          title: Text(AppLocalizations.of(context).translate('add_exception')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_outlined),
                title: Text(selectedDate),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: now,
                    firstDate: now.subtract(const Duration(days: 1)),
                    lastDate: now.add(const Duration(days: 365)),
                  );
                  if (picked != null) {
                    setModalState(() {
                      selectedDate =
                          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-'
                          '${picked.day.toString().padLeft(2, '0')}';
                    });
                  }
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  AppLocalizations.of(context).translate('closed_all_day'),
                ),
                value: closed,
                onChanged: (v) => setModalState(() => closed = v),
              ),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(AppLocalizations.of(context).translate('cancel')),
            ),
            FilledButton(
              onPressed: () async {
                if (_useCase == null) return;
                if (_workshopScope && _hasWorkshop) {
                  await _useCase.createWorkshopException(
                    workshopId: widget.workshopId!,
                    date: selectedDate,
                    closed: closed,
                    openTime: closed ? null : '09:00:00',
                    closeTime: closed ? null : '13:00:00',
                    reason: reasonController.text,
                  );
                } else {
                  await _useCase.createBranchException(
                    branchId: widget.branchId,
                    date: selectedDate,
                    closed: closed,
                    openTime: closed ? null : '09:00:00',
                    closeTime: closed ? null : '13:00:00',
                    reason: reasonController.text,
                  );
                }
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                await _load();
              },
              child: Text(AppLocalizations.of(context).translate('save')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return Scaffold(
      backgroundColor: DriveOSColors.warmNeutral,
      body: DriveOSCollapsibleHeaderBody(
        header: DriveOSPageHeader(
          title: loc.translate('operating_hours_title'),
          showBackButton: true,
          actions: [
            TextButton(
              onPressed: _isSaving ? null : _saveSchedule,
              child: Text(
                loc.translate('save'),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        body: _isLoading
            ? const DriveOSSkeletonDetail()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                children: [
                  if (_hasWorkshop) ...[
                    SegmentedButton<bool>(
                      segments: [
                        ButtonSegment<bool>(
                          value: false,
                          label: Text(loc.translate('branch_scope')),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text(loc.translate('workshop_scope')),
                        ),
                      ],
                      selected: {_workshopScope},
                      onSelectionChanged: (s) {
                        setState(() => _workshopScope = s.first);
                        _load();
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                  ..._days.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final day = entry.value;
                    final label = loc.translate(
                      _dayKeys[day.dayOfWeek] ?? 'weekday_monday',
                    );
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: DriveOSColors.borderSlate),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ),
                          if (day.active) ...[
                            TextButton(
                              onPressed: () async {
                                final picked = await showDriveOSTimePickerSheet(
                                  context,
                                  initialTime: _parseTime(
                                    day.openTime,
                                    const TimeOfDay(hour: 8, minute: 0),
                                  ),
                                );
                                if (picked != null) {
                                  setState(() {
                                    _days[idx] = day.copyWith(
                                      openTime: _formatTime(picked),
                                    );
                                  });
                                }
                              },
                              child: Text(_shortTime(day.openTime, '08:00')),
                            ),
                            const Text('–'),
                            TextButton(
                              onPressed: () async {
                                final picked = await showDriveOSTimePickerSheet(
                                  context,
                                  initialTime: _parseTime(
                                    day.closeTime,
                                    const TimeOfDay(hour: 18, minute: 0),
                                  ),
                                );
                                if (picked != null) {
                                  setState(() {
                                    _days[idx] = day.copyWith(
                                      closeTime: _formatTime(picked),
                                    );
                                  });
                                }
                              },
                              child: Text(_shortTime(day.closeTime, '18:00')),
                            ),
                          ],
                          Switch(
                            value: day.active,
                            onChanged: (val) {
                              setState(() {
                                _days[idx] = day.copyWith(
                                  active: val,
                                  openTime: val
                                      ? (day.openTime ?? '08:00:00')
                                      : day.openTime,
                                  closeTime: val
                                      ? (day.closeTime ?? '18:00:00')
                                      : day.closeTime,
                                );
                              });
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                  if (!_workshopScope && _hasWorkshop)
                    OutlinedButton(
                      onPressed: _isSaving ? null : _resetToWorkshop,
                      child: Text(loc.translate('reset_to_workshop')),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        loc.translate('exceptions_title'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _showAddExceptionDialog,
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(loc.translate('add_exception')),
                      ),
                    ],
                  ),
                  if (_exceptions.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        loc.translate('no_exceptions'),
                        style: TextStyle(
                          color: DriveOSColors.graphiteText
                              .withValues(alpha: 0.65),
                        ),
                      ),
                    )
                  else
                    ..._exceptions.map(
                      (ex) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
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
                                    ex.date,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: DriveOSColors.graphiteText,
                                    ),
                                  ),
                                  if (ex.reason != null &&
                                      ex.reason!.isNotEmpty)
                                    Text(
                                      ex.reason!,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: DriveOSColors.graphiteText
                                            .withValues(alpha: 0.68),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: DriveOSColors.severityCrimson,
                              ),
                              onPressed: () async {
                                if (_useCase == null) return;
                                if (_workshopScope && _hasWorkshop) {
                                  await _useCase.deleteWorkshopException(
                                    workshopId: widget.workshopId!,
                                    exceptionId: ex.id,
                                  );
                                } else {
                                  await _useCase.deleteBranchException(
                                    branchId: widget.branchId,
                                    exceptionId: ex.id,
                                  );
                                }
                                await _load();
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
