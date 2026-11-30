import 'package:flutter/material.dart';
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
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/controllers/telemetry_view_model.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/dtc_detail_page.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';
import 'package:mobile_application_driveos/features/iot/presentation/widgets/dtc_alert_card.dart';
import 'package:mobile_application_driveos/features/operations/presentation/controllers/work_orders_view_model.dart';
import 'package:mobile_application_driveos/features/operations/presentation/views/create_work_order_page.dart';

/// Workshop IoT & OBD2 telemetry dashboard showing registered devices, active
/// vehicle links, live snapshot access, and severity-filtered DTC alerts.
class TelemetryDashboardPage extends StatefulWidget {
  /// Optional injected [TelemetryViewModel] for testing.
  final TelemetryViewModel? viewModel;

  /// Optional explicit branch identifier override.
  final String? branchId;

  /// Creates a [TelemetryDashboardPage].
  const TelemetryDashboardPage({
    super.key,
    this.viewModel,
    this.branchId,
  });

  @override
  State<TelemetryDashboardPage> createState() => _TelemetryDashboardPageState();
}

class _TelemetryDashboardPageState extends State<TelemetryDashboardPage>
    with SingleTickerProviderStateMixin {
  static const List<String?> _severities = [
    null,
    'CRITICAL',
    'WARNING',
  ];

  late final TelemetryViewModel _viewModel;
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _viewModel = widget.viewModel ?? getIt<TelemetryViewModel>();
    _tabController = TabController(length: _severities.length, vsync: this);
    _tabController.addListener(_handleTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _viewModel.loadTelemetry(widget.branchId);
    });
  }

  void _handleTabChanged() {
    if (_tabController.indexIsChanging) return;
    _viewModel.filterBySeverity(_severities[_tabController.index]);
  }

  @override
  void dispose() {
    _tabController.removeListener(_handleTabChanged);
    _tabController.dispose();
    super.dispose();
  }

  void _openLiveSensors([String? vehicleId]) {
    final targetVehicleId = vehicleId ??
        _viewModel.selectedVehicleId ??
        (_viewModel.registrations.isNotEmpty
            ? _viewModel.registrations.first.vehicleId
            : _viewModel.dtcAlerts.isNotEmpty
                ? _viewModel.dtcAlerts.first.vehicleId
                : _viewModel.fallbackVehicleId);
    if (targetVehicleId.isEmpty) {
      DriveOSToast.show(
        context,
        AppLocalizations.of(context).translate('no_sensor_data'),
        type: DriveOSToastType.warning,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveSensorsMonitorPage(
          vehicleId: targetVehicleId,
          vehicleLabel: _viewModel.vehicleLabel(targetVehicleId),
        ),
      ),
    );
  }

  void _openWorkOrderFromDtc(DtcAlert alert) {
    if (!getIt.isRegistered<WorkOrdersViewModel>()) return;
    final vm = getIt<WorkOrdersViewModel>();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CreateWorkOrderPage(viewModel: vm),
      ),
    );
  }

  Future<void> _showRegisterDeviceSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RegisterDeviceSheetContent(viewModel: _viewModel),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final vm = _viewModel;
        final allAlerts = vm.alertsForSeverity(null);
        final criticalAlerts = vm.alertsForSeverity('CRITICAL');
        final warningAlerts = vm.alertsForSeverity('WARNING');

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(bottom: 84),
            child: DriveOSPrimaryPillButton(
              key: const Key('fab_register_obd2'),
              onPressed: _showRegisterDeviceSheet,
              icon: Icons.bluetooth_searching_rounded,
              label: loc.translate('register_obd2'),
            ),
          ),
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: loc.translate('telemetry_title'),
              subtitle: vm.activeBranchName.isNotEmpty
                  ? 'DTC Alerts & Snapshots · ${vm.activeBranchName}'
                  : 'DTC Alerts & Snapshots',
            ),
            body: Column(
              children: [
                // Snapshot Access Card
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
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
                    child: Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const _TelemetryChip(
                                icon: Icons.history_toggle_off_rounded,
                                label: 'OBD2 Snapshots',
                                color: DriveOSColors.primaryBlue,
                              ),
                              _TelemetryChip(
                                icon: Icons.bluetooth_connected_rounded,
                                label:
                                    '${vm.devices.length} OBD2 · ${vm.registrations.length} Active',
                                color: DriveOSColors.secondaryTeal,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        DriveOSPrimaryPillButton(
                          label: 'Latest Snapshot',
                          icon: Icons.analytics_outlined,
                          onPressed: () => _openLiveSensors(),
                        ),
                      ],
                    ),
                  ),
                ),

                if (vm.alertVehicleIds.length > 1) ...[
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: vm.alertVehicleIds.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final isAll = index == 0;
                        final vehicleId =
                            isAll ? null : vm.alertVehicleIds[index - 1];
                        final selected = vm.selectedVehicleId == vehicleId;
                        final label = isAll
                            ? 'All Vehicles (${vm.dtcAlerts.length})'
                            : '${vm.vehicleShortLabel(vehicleId!)} (${vm.alertCountForVehicle(vehicleId)})';
                        return GestureDetector(
                          onTap: () => vm.selectVehicleFilter(vehicleId),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? DriveOSColors.primaryBlue.withAlpha(20)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? DriveOSColors.primaryBlue
                                    : DriveOSColors.borderSlate,
                                width: selected ? 1.3 : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isAll
                                      ? Icons.filter_list_rounded
                                      : Icons.directions_car_outlined,
                                  size: 13.5,
                                  color: selected
                                      ? DriveOSColors.primaryBlue
                                      : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  label,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: selected
                                        ? DriveOSColors.primaryBlue
                                        : DriveOSColors.graphiteText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                DriveOSKanbanTabBar(
                  controller: _tabController,
                  tabs: [
                    DriveOSKanbanTabItem(
                      label: loc.translate('all_tab'),
                      count: allAlerts.length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('critical_severity'),
                      count: criticalAlerts.length,
                    ),
                    DriveOSKanbanTabItem(
                      label: loc.translate('warning_severity'),
                      count: warningAlerts.length,
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                if (vm.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: AuthErrorBanner(message: vm.errorMessage!),
                  ),

                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: _severities
                        .map((sev) => _buildAlertsTab(vm, sev, loc))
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

  Widget _buildAlertsTab(
    TelemetryViewModel vm,
    String? severity,
    AppLocalizations loc,
  ) {
    final tabAlerts = vm.alertsForSeverity(severity);
    return DriveOSPullToRefresh(
      key: severity == null ? const Key('telemetry_list') : null,
      onRefresh: () => vm.loadTelemetry(widget.branchId),
      child: DriveOSContentTransition(
        child: vm.isLoading && tabAlerts.isEmpty
            ? const DriveOSSkeletonCardList(
                key: ValueKey('telemetry_skeleton'),
              )
            : tabAlerts.isEmpty
                ? ListView(
                    key: severity == null
                        ? const ValueKey('telemetry_empty')
                        : null,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(32, 64, 32, 120),
                    children: [
                      const Center(
                        child: DriveOSEmptyStateIcon(
                          icon: Icons.sensors_outlined,
                          color: DriveOSColors.secondaryTeal,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        loc.translate('no_dtc_alerts'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: DriveOSColors.graphiteText,
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 120),
                    itemCount: tabAlerts.length,
                    itemBuilder: (context, index) {
                      final alert = tabAlerts[index];
                      final vehicle = vm.vehiclesById[alert.vehicleId];
                      final vLabel = vm.vehicleLabel(alert.vehicleId);
                      return DtcAlertCard(
                        alert: alert,
                        vehicleLabel: vLabel,
                        customerName: vehicle?.customerName,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DtcDetailPage(
                                alert: alert,
                                vehicleLabel: vLabel,
                                vehicle: vehicle,
                              ),
                            ),
                          );
                        },
                        onViewSensors: () => _openLiveSensors(alert.vehicleId),
                        onOpenWorkOrder: () => _openWorkOrderFromDtc(alert),
                      );
                    },
                  ),
      ),
    );
  }
}

class _TelemetryChip extends StatelessWidget {
  const _TelemetryChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withAlpha(18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

enum _DetectedObd2Type { unknown, mac, imei, serial }

class _RegisterDeviceSheetContent extends StatefulWidget {
  const _RegisterDeviceSheetContent({required this.viewModel});

  final TelemetryViewModel viewModel;

  @override
  State<_RegisterDeviceSheetContent> createState() =>
      _RegisterDeviceSheetContentState();
}

class _RegisterDeviceSheetContentState
    extends State<_RegisterDeviceSheetContent> {
  static final RegExp _macRegExp = RegExp(
    r'^([0-9A-Fa-f]{2}[:-]){5}([0-9A-Fa-f]{2})$',
  );
  static final RegExp _imeiRegExp = RegExp(r'^\d{15}$');

  final _identifierController = TextEditingController();
  final _vehicleIdController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  late final List<Obd2Device> _availableDevices = widget.viewModel.devices
      .where((d) => d.status.toUpperCase() == 'AVAILABLE')
      .toList();
  late final _fleetVehicles = widget.viewModel.fleetVehicles;

  bool _linkMode = false;
  _DetectedObd2Type _detectedType = _DetectedObd2Type.unknown;
  late String? _selectedDeviceId =
      _availableDevices.isNotEmpty ? _availableDevices.first.id : null;
  late String? _selectedVehicleId =
      _fleetVehicles.isNotEmpty ? _fleetVehicles.first.id : null;
  bool _isSaving = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _vehicleIdController.dispose();
    super.dispose();
  }

  _DetectedObd2Type _detectType(String raw) {
    final cleaned = raw.trim();
    if (cleaned.isEmpty) return _DetectedObd2Type.unknown;
    if (_macRegExp.hasMatch(cleaned)) return _DetectedObd2Type.mac;
    if (_imeiRegExp.hasMatch(cleaned)) return _DetectedObd2Type.imei;
    return _DetectedObd2Type.serial;
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final value = _identifierController.text.trim();
    final detected = _detectType(value);
    final resolvedVehicleId = _fleetVehicles.isNotEmpty
        ? (_selectedVehicleId ?? '')
        : _vehicleIdController.text.trim();
    final ok = _linkMode && _selectedDeviceId != null
        ? await widget.viewModel.linkDeviceToVehicle(
            obd2DeviceId: _selectedDeviceId!,
            vehicleId: resolvedVehicleId,
          )
        : await widget.viewModel.registerDevice(
            macAddress: detected == _DetectedObd2Type.mac ? value : null,
            imei: detected == _DetectedObd2Type.imei ? value : null,
            serialNumber: detected == _DetectedObd2Type.serial ? value : null,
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
                          loc.translate('register_obd2'),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: DriveOSColors.graphiteText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _linkMode
                              ? 'Link available dongle to vehicle'
                              : 'Add OBD2 hardware to active branch',
                          style: const TextStyle(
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
              if (_availableDevices.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: DriveOSColors.warmNeutral,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: DriveOSColors.borderSlate),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: _SheetModePill(
                          icon: Icons.bluetooth_rounded,
                          label: 'New Dongle',
                          selected: !_linkMode,
                          onTap: () => setState(() => _linkMode = false),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: _SheetModePill(
                          icon: Icons.link_rounded,
                          label: 'Link Vehicle',
                          selected: _linkMode,
                          onTap: () => setState(() => _linkMode = true),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (!_linkMode) ...[
                TextFormField(
                  controller: _identifierController,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (value) {
                    final next = _detectType(value);
                    if (next != _detectedType) {
                      setState(() => _detectedType = next);
                    }
                  },
                  decoration: authInputDecoration(
                    hintText: 'MAC, Serial Number, or IMEI',
                    prefixIcon: switch (_detectedType) {
                      _DetectedObd2Type.mac =>
                        Icons.bluetooth_searching_rounded,
                      _DetectedObd2Type.imei => Icons.sim_card_outlined,
                      _DetectedObd2Type.serial => Icons.qr_code_rounded,
                      _DetectedObd2Type.unknown => Icons.memory_rounded,
                    },
                  ).copyWith(labelText: 'Device Identifier'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      _detectedType == _DetectedObd2Type.unknown
                          ? Icons.info_outline_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 14,
                      color: _detectedType == _DetectedObd2Type.unknown
                          ? const Color(0xFF64748B)
                          : DriveOSColors.preventiveGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        switch (_detectedType) {
                          _DetectedObd2Type.mac =>
                            'Detected: Bluetooth MAC Address',
                          _DetectedObd2Type.imei =>
                            'Detected: Cellular IMEI (15 digits)',
                          _DetectedObd2Type.serial =>
                            'Detected: Hardware Serial Number',
                          _DetectedObd2Type.unknown =>
                            'Enter MAC (AA:BB:CC:11:22:33), Serial (SN-...), or 15-digit IMEI',
                        },
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              _detectedType == _DetectedObd2Type.unknown
                                  ? FontWeight.w500
                                  : FontWeight.w600,
                          color: _detectedType == _DetectedObd2Type.unknown
                              ? const Color(0xFF64748B)
                              : DriveOSColors.preventiveGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedDeviceId,
                  isExpanded: true,
                  decoration: authInputDecoration(
                    hintText: 'Select OBD2 dongle',
                    prefixIcon: Icons.memory_rounded,
                  ).copyWith(labelText: 'OBD2 Device'),
                  items: _availableDevices
                      .map(
                        (d) => DropdownMenuItem(
                          value: d.id,
                          child: Text(
                            d.displayIdentifier,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() => _selectedDeviceId = value);
                  },
                ),
                const SizedBox(height: 12),
                if (_fleetVehicles.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _selectedVehicleId,
                    isExpanded: true,
                    decoration: authInputDecoration(
                      hintText: 'Select vehicle',
                      prefixIcon: Icons.directions_car_outlined,
                    ).copyWith(labelText: 'Vehicle'),
                    items: _fleetVehicles
                        .map(
                          (v) => DropdownMenuItem(
                            value: v.id,
                            child: Text(
                              '${v.plate} · ${v.brand} ${v.model}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      setState(() => _selectedVehicleId = value);
                    },
                  )
                else
                  TextFormField(
                    controller: _vehicleIdController,
                    decoration: authInputDecoration(
                      hintText: 'Vehicle UUID',
                      prefixIcon: Icons.directions_car_outlined,
                    ).copyWith(labelText: 'Vehicle ID'),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Required' : null,
                  ),
              ],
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

class _SheetModePill extends StatelessWidget {
  const _SheetModePill({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: const Color(0xFF0F172A).withAlpha(14),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected
                  ? DriveOSColors.primaryBlue
                  : const Color(0xFF64748B),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected
                      ? DriveOSColors.graphiteText
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
