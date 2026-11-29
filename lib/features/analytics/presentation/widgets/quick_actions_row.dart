import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Minimalist horizontal quick-action pills matching the DriveOS branch palette.
class QuickActionsRow extends StatelessWidget {
  /// Callback to navigate to Work Orders.
  final VoidCallback? onOrders;

  /// Callback to navigate to Appointments.
  final VoidCallback? onAppointments;

  /// Callback to navigate to Inventory.
  final VoidCallback? onInventory;

  /// Callback to navigate to Billing.
  final VoidCallback? onBilling;

  /// Creates a [QuickActionsRow].
  const QuickActionsRow({
    super.key,
    this.onOrders,
    this.onAppointments,
    this.onInventory,
    this.onBilling,
  });

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _ActionPill(
            label: loc.translate('orders_tab'),
            icon: Icons.build_outlined,
            color: DriveOSColors.primaryBlue,
            onTap: onOrders,
          ),
          const SizedBox(width: 10),
          _ActionPill(
            label: loc.translate('appointments_tab'),
            icon: Icons.calendar_today_outlined,
            color: DriveOSColors.secondaryTeal,
            onTap: onAppointments,
          ),
          const SizedBox(width: 10),
          _ActionPill(
            label: loc.translate('inventory_tab'),
            icon: Icons.inventory_2_outlined,
            color: DriveOSColors.preventiveGreen,
            onTap: onInventory,
          ),
          const SizedBox(width: 10),
          _ActionPill(
            label: loc.translate('billing_title'),
            icon: Icons.receipt_long_outlined,
            color: const Color(0xFF0F172A),
            onTap: onBilling,
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _ActionPill({
    required this.label,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: color.withAlpha(20),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: color),
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: DriveOSColors.graphiteText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
