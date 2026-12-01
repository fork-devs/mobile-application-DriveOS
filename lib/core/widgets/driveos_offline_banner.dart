import 'package:flutter/material.dart';
import 'package:mobile_application_driveos/core/localization/app_localizations.dart';
import 'package:mobile_application_driveos/core/offline/offline_sync_service.dart';
import 'package:mobile_application_driveos/core/theme/app_theme.dart';

/// Compact global banner displaying offline status and queued sync count.
class DriveOSOfflineBanner extends StatelessWidget {
  /// The offline sync service driving connectivity and queue state.
  final OfflineSyncService syncService;

  /// Creates a [DriveOSOfflineBanner].
  const DriveOSOfflineBanner({super.key, required this.syncService});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        syncService.isOffline,
        syncService.pendingCount,
        syncService.isSyncing,
      ]),
      builder: (context, _) {
        final offline = syncService.isOffline.value;
        final pending = syncService.pendingCount.value;
        final syncing = syncService.isSyncing.value;
        if (!offline && pending == 0 && !syncing) {
          return const SizedBox.shrink();
        }

        final loc = AppLocalizations.of(context);
        final color = offline
            ? DriveOSColors.severityAmber
            : DriveOSColors.primaryBlue;
        final message = syncing
            ? loc.translate('syncing_banner')
            : (pending > 0
                  ? '$pending ${loc.translate('pending_sync_banner')}'
                  : loc.translate('offline_mode_banner'));

        return Material(
          color: color,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(
                children: [
                  Icon(
                    syncing
                        ? Icons.sync_rounded
                        : (offline
                              ? Icons.cloud_off_rounded
                              : Icons.cloud_upload_outlined),
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      message,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (pending > 0 && !syncing)
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 28),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: syncService.flush,
                      child: Text(
                        loc.translate('sync_now'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
