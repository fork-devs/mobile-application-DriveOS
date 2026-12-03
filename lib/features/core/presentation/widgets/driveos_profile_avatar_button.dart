import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_application_driveos/core/di/dependency_injection.dart';
import 'package:mobile_application_driveos/core/storage/session_storage.dart';
import 'package:mobile_application_driveos/core/widgets/driveos_liquid_button.dart';
import 'package:mobile_application_driveos/features/core/application/usecases/manage_profiles.dart';

/// Reactive cache for the authenticated user's profile image URL so every
/// header avatar button stays in sync without duplicating `/profiles/me` calls.
class DriveOSProfileAvatarStore {
  DriveOSProfileAvatarStore._();

  /// Notifier broadcasting the active user's profile image URL.
  static final ValueNotifier<String?> imageUrlNotifier =
      ValueNotifier<String?>(null);

  static bool _hasFetched = false;
  static bool _isFetching = false;

  /// Updates the cached [url] and notifies all listening avatar buttons.
  static void setImageUrl(String? url) {
    final normalized =
        (url != null && url.trim().isNotEmpty) ? url.trim() : null;
    if (imageUrlNotifier.value != normalized) {
      imageUrlNotifier.value = normalized;
    }
    _hasFetched = true;
  }

  /// Clears the cached avatar URL on logout or session reset.
  static void clear() {
    imageUrlNotifier.value = null;
    _hasFetched = false;
    _isFetching = false;
  }

  /// Loads the authenticated user's profile image once if not already fetched.
  static Future<void> ensureLoaded() async {
    if (_hasFetched || _isFetching) return;
    if (!getIt.isRegistered<SessionStorage>() ||
        !getIt.isRegistered<GetMyProfileContext>()) {
      return;
    }
    final session = getIt<SessionStorage>();
    if (!session.isAuthenticated) return;

    _isFetching = true;
    try {
      final ctx = await getIt<GetMyProfileContext>().call();
      final resolvedUrl = ctx.owner?.profileImageUrl ??
          ctx.employee?.profileImageUrl ??
          ctx.customer?['profileImageUrl']?.toString();
      setImageUrl(resolvedUrl);
    } catch (_) {
      // Keep fallback icon quietly if network/context lookup fails.
    } finally {
      _isFetching = false;
    }
  }
}

/// Header profile button that renders the user's profile photo when available,
/// falling back to [DriveOSLiquidIconButton] with a person icon otherwise.
class DriveOSProfileAvatarButton extends StatefulWidget {
  /// Tooltip shown on long press.
  final String tooltip;

  /// Whether the button sits on a dark header background.
  final bool onDarkBackground;

  /// Optional custom tap callback (defaults to `context.push('/profile')`).
  final VoidCallback? onPressed;

  /// Outer button diameter in logical pixels.
  final double size;

  /// Creates a [DriveOSProfileAvatarButton].
  const DriveOSProfileAvatarButton({
    super.key,
    this.tooltip = 'Profile',
    this.onDarkBackground = true,
    this.onPressed,
    this.size = 40,
  });

  @override
  State<DriveOSProfileAvatarButton> createState() =>
      _DriveOSProfileAvatarButtonState();
}

class _DriveOSProfileAvatarButtonState
    extends State<DriveOSProfileAvatarButton> {
  @override
  void initState() {
    super.initState();
    DriveOSProfileAvatarStore.ensureLoaded();
  }

  void _handleTap() {
    if (widget.onPressed != null) {
      widget.onPressed!();
      return;
    }
    context.push('/profile');
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: DriveOSProfileAvatarStore.imageUrlNotifier,
      builder: (context, imageUrl, _) {
        if (imageUrl == null || imageUrl.isEmpty) {
          return DriveOSLiquidIconButton(
            key: const Key('btn_profile_avatar'),
            icon: Icons.person_outline_rounded,
            tooltip: widget.tooltip,
            onDarkBackground: widget.onDarkBackground,
            size: widget.size,
            onPressed: _handleTap,
          );
        }

        final button = Material(
          key: const Key('btn_profile_avatar'),
          color: Colors.transparent,
          child: InkWell(
            onTap: _handleTap,
            customBorder: const CircleBorder(),
            child: Container(
              width: widget.size,
              height: widget.size,
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withAlpha(180),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(32),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: ClipOval(
                child: Image.network(
                  imageUrl,
                  key: ValueKey(imageUrl),
                  fit: BoxFit.cover,
                  frameBuilder:
                      (context, child, frame, wasSynchronouslyLoaded) {
                    if (wasSynchronouslyLoaded) return child;
                    return AnimatedOpacity(
                      opacity: frame == null ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: child,
                    );
                  },
                  errorBuilder: (_, _, _) => Container(
                    color: Colors.white.withAlpha(24),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        if (widget.tooltip.isNotEmpty) {
          return Tooltip(message: widget.tooltip, child: button);
        }
        return button;
      },
    );
  }
}
