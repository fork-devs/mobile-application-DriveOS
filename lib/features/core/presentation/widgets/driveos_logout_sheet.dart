import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Shows a confirmation bottom sheet before signing out of DriveOS Mobile.
Future<bool> showDriveOSLogoutSheet(BuildContext context) async {
  final loc = AppLocalizations.of(context);
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: DriveOSColors.borderSlate,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              loc.translate('logout_confirm_title'),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: DriveOSColors.graphiteText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loc.translate('logout_confirm_subtitle'),
              style: TextStyle(
                fontSize: 13.5,
                color: DriveOSColors.graphiteText.withValues(alpha: 0.68),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(false),
                    child: Text(loc.translate('cancel')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: DriveOSColors.severityCrimson,
                    ),
                    onPressed: () => Navigator.of(sheetCtx).pop(true),
                    child: Text(loc.translate('sign_out')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}
