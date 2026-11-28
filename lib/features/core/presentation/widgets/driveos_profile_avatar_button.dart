import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Header avatar button navigating to the user's `/profile` screen.
class DriveOSProfileAvatarButton extends StatelessWidget {
  /// Tooltip shown on long press.
  final String tooltip;

  /// Optional custom tap callback (defaults to `context.push('/profile')`).
  final VoidCallback? onPressed;

  /// Creates a [DriveOSProfileAvatarButton].
  const DriveOSProfileAvatarButton({
    super.key,
    this.tooltip = 'Profile',
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: const Key('btn_profile_avatar'),
      tooltip: tooltip,
      onPressed: onPressed ?? () => context.push('/profile'),
      icon: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
        ),
        child: const Icon(
          Icons.person_outline_rounded,
          color: Colors.white,
          size: 19,
        ),
      ),
    );
  }
}
