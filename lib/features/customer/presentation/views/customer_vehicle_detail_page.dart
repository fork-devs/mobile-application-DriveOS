import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_navy_banner_fallback.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_page_header.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_primary_pill_button.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_toast.dart';
import 'package:mobile_application_driveos/features/customer/presentation/controllers/customer_home_view_model.dart';
import 'package:mobile_application_driveos/features/customer/presentation/widgets/customer_booking_and_vehicle_sheets.dart';
import 'package:mobile_application_driveos/features/fleet/domain/fleet_domain.dart';
import 'package:mobile_application_driveos/features/iot/domain/iot_domain.dart';
import 'package:mobile_application_driveos/features/iot/presentation/views/live_sensors_monitor_page.dart';

/// Detailed view of a customer's [Vehicle] allowing photo updates, metadata
/// editing (`brand`, `model`, `year`, `vin`), and OBD-II snapshot inspection.
class CustomerVehicleDetailPage extends StatelessWidget {
  /// Identifier of the vehicle to display.
  final String vehicleId;

  /// Customer portal ViewModel holding live vehicle and DTC state.
  final CustomerHomeViewModel viewModel;

  /// Creates a [CustomerVehicleDetailPage].
  const CustomerVehicleDetailPage({
    super.key,
    required this.vehicleId,
    required this.viewModel,
  });

  Future<void> _pickAndUploadPhoto(
    BuildContext context,
    Vehicle vehicle,
  ) async {
    final loc = AppLocalizations.of(context);
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null || !context.mounted) return;

    final ok = await viewModel.uploadVehiclePhoto(
      vehicleId: vehicle.id,
      filePath: picked.path,
    );
    if (!context.mounted) return;
    DriveOSToast.show(
      context,
      ok
          ? loc.translate('vehicle_photo_updated')
          : (viewModel.errorMessage ??
                loc.translate('unable_update_vehicle_photo')),
      type: ok ? DriveOSToastType.success : DriveOSToastType.error,
    );
  }

  Future<void> _openEditSheet(BuildContext context, Vehicle vehicle) async {
    final updated = await showCustomerEditVehicleSheet(
      context,
      viewModel,
      vehicle,
    );
    if (updated != null && context.mounted) {
      DriveOSToast.show(
        context,
        'Vehicle ${updated.plate} updated successfully.',
        type: DriveOSToastType.success,
      );
    }
  }

  void _openObd2Snapshot(BuildContext context, Vehicle vehicle) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveSensorsMonitorPage(
          vehicleId: vehicle.id,
          vehicleLabel: '${vehicle.plate} · ${vehicle.brand} ${vehicle.model}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);

    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final vehicle = viewModel.vehicles
            .where((v) => v.id == vehicleId)
            .firstOrNull;
        if (vehicle == null) {
          return Scaffold(
            backgroundColor: DriveOSColors.warmNeutral,
            body: DriveOSCollapsibleHeaderBody(
              header: DriveOSPageHeader(
                title: loc.translate('vehicle_details_title'),
                showBackButton: true,
              ),
              body: Center(child: Text(loc.translate('vehicle_not_found'))),
            ),
          );
        }

        final isUploading = viewModel.uploadingVehicleId == vehicle.id;
        final hasImage =
            vehicle.imageUrl != null && vehicle.imageUrl!.isNotEmpty;
        final alerts = viewModel.dtcAlertsForVehicle(vehicle.id);

        return Scaffold(
          backgroundColor: DriveOSColors.warmNeutral,
          body: DriveOSCollapsibleHeaderBody(
            header: DriveOSPageHeader(
              title: '${vehicle.brand} ${vehicle.model}',
              subtitle: vehicle.plate,
              showBackButton: true,
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                // Vehicle Photo Banner
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 200,
                        width: double.infinity,
                        child: hasImage
                            ? Image.network(
                                vehicle.imageUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const DriveOSNavyBannerFallback(
                                      watermarkIcon:
                                          Icons.directions_car_rounded,
                                    ),
                              )
                            : const DriveOSNavyBannerFallback(
                                watermarkIcon: Icons.directions_car_rounded,
                              ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: FilledButton.icon(
                        key: Key('btn_upload_vehicle_photo_${vehicle.id}'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(
                            0xFF0F172A,
                          ).withValues(alpha: 0.84),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: isUploading
                            ? null
                            : () => _pickAndUploadPhoto(context, vehicle),
                        icon: isUploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.add_a_photo_outlined, size: 17),
                        label: Text(loc.translate('upload_vehicle_photo')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Specifications Card
                Container(
                  padding: const EdgeInsets.all(18),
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
                          const Icon(
                            Icons.directions_car_outlined,
                            size: 18,
                            color: DriveOSColors.primaryBlue,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              loc.translate('vehicle_info_section'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: DriveOSColors.graphiteText,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            key: Key('btn_edit_vehicle_${vehicle.id}'),
                            onPressed: () => _openEditSheet(context, vehicle),
                            icon: const Icon(Icons.edit_outlined, size: 17),
                            label: Text(loc.translate('edit_label')),
                          ),
                        ],
                      ),
                      const Divider(height: 18),
                      _SpecRow(
                        label: loc.translate('license_plate'),
                        value: vehicle.plate,
                      ),
                      const SizedBox(height: 10),
                      _SpecRow(
                        label: loc.translate('vehicle_brand'),
                        value: vehicle.brand,
                      ),
                      const SizedBox(height: 10),
                      _SpecRow(
                        label: loc.translate('vehicle_model'),
                        value: vehicle.model,
                      ),
                      const SizedBox(height: 10),
                      _SpecRow(
                        label: loc.translate('vehicle_year'),
                        value: '${vehicle.year}',
                      ),
                      const SizedBox(height: 10),
                      _SpecRow(
                        label: loc.translate('vehicle_vin'),
                        value: vehicle.vin.isNotEmpty ? vehicle.vin : '—',
                      ),
                      const SizedBox(height: 10),
                      _SpecRow(
                        label: loc.translate('validation_status'),
                        value: vehicle.validationStatus,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // OBD-II Diagnostics Card
                Container(
                  padding: const EdgeInsets.all(18),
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
                          Icon(
                            Icons.sensors_rounded,
                            size: 18,
                            color: alerts.isNotEmpty
                                ? DriveOSColors.severityCrimson
                                : DriveOSColors.secondaryTeal,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              loc.translate('obd2_diagnostics_title'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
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
                              color:
                                  (alerts.isNotEmpty
                                          ? DriveOSColors.severityCrimson
                                          : DriveOSColors.secondaryTeal)
                                      .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              alerts.isNotEmpty
                                  ? '${alerts.length} DTC'
                                  : 'OBD-II OK',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: alerts.isNotEmpty
                                    ? DriveOSColors.severityCrimson
                                    : DriveOSColors.secondaryTeal,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (alerts.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ...alerts.map((a) => _DtcAlertTile(alert: a)),
                      ] else ...[
                        const SizedBox(height: 10),
                        Text(
                          loc.translate('no_dtc_for_vehicle'),
                          style: TextStyle(
                            fontSize: 13,
                            color: DriveOSColors.graphiteText.withValues(
                              alpha: 0.65,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: DriveOSPrimaryPillButton(
                          label: loc.translate('latest_snapshot'),
                          icon: Icons.speed_rounded,
                          onPressed: () => _openObd2Snapshot(context, vehicle),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SpecRow extends StatelessWidget {
  final String label;
  final String value;

  const _SpecRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: DriveOSColors.graphiteText.withValues(alpha: 0.65),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: DriveOSColors.graphiteText,
            ),
          ),
        ),
      ],
    );
  }
}

class _DtcAlertTile extends StatelessWidget {
  final DtcAlert alert;

  const _DtcAlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: DriveOSColors.severityCrimson.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: DriveOSColors.severityCrimson.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: DriveOSColors.severityCrimson,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              alert.dtcCode,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                fontFamily: 'monospace',
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              alert.description,
              style: const TextStyle(
                fontSize: 12.5,
                color: DriveOSColors.graphiteText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
